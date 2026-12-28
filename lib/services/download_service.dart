import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/playlist.dart';
import '../models/song.dart';
import 'audio_identity.dart';
import 'audio_tag_writer.dart';
import 'cover_art.dart';
import 'database_helper.dart';
import 'download_source.dart';
import 'external_audio_import.dart';
import 'library_storage.dart';
import 'library_tidy_service.dart';
import 'lyrics_service.dart';
import 'metadata_service.dart';
import 'storage_service.dart';
import 'app_log.dart';

/// Qué pasó con una descarga, para que la UI diga algo útil.
enum DownloadOutcome {
  /// Canción nueva: archivo escrito y fila creada.
  inserted,

  /// Ya estaba en la biblioteca (mismo hash de audio). No se duplicaron
  /// bytes; solo se añadió a la playlist destino si faltaba.
  alreadyInLibrary,
}

class DownloadResult {
  final DownloadOutcome outcome;
  final Song song;

  /// La pista tal como se usó de verdad: la resuelta si hubo `resolveFirst`,
  /// la de entrada si no.
  final RemoteTrack track;

  const DownloadResult(this.outcome, this.song, this.track);
}

/// Convierte una pista remota en una canción de la biblioteca local.
///
/// El invariante que gobierna todo este archivo: **tras una descarga, el
/// siguiente escaneo debe clasificar el archivo como `unchanged`**, nunca
/// como `inserted` ni `moved`. Por eso la identidad se calcula con
/// [AudioIdentityService] —el mismo código que usa el scanner— leyendo por
/// SAF el archivo ya pegado, y por eso `fileSize`/`modifiedAt` se leen con
/// `stat()` DESPUÉS de pegar y no se asumen. Ver CLAUDE.md DD2/DD3.
class DownloadService {
  final DownloadSource _source;
  final StorageService _storage;
  final DatabaseHelper _db;
  final LibraryStorage _libraryStorage;
  final AudioIdentityService _identity;
  final AudioTagWriter _tags;
  final http.Client Function() _clientFactory;
  final String? Function()? _playingSongId;
  late final LibraryTidyService _tidy;

  DownloadService({
    required DownloadSource source,
    StorageService? storage,
    DatabaseHelper? db,
    LibraryStorage? libraryStorage,
    LibraryTidyService? tidyService,
    String? Function()? playingSongId,
    http.Client Function()? clientFactory,
    AudioTagWriter tagWriter = const AudioTagWriter(),
  })  : _source = source,
        _storage = storage ?? StorageService(),
        _db = db ?? DatabaseHelper.instance,
        _libraryStorage = libraryStorage ?? defaultLibraryStorage(),
        _identity = AudioIdentityService(),
        _tags = tagWriter,
        _playingSongId = playingSongId,
        _clientFactory = clientFactory ?? (() => http.Client()) {
    _tidy = tidyService ??
        LibraryTidyService(storage: _libraryStorage, storageService: _storage, db: _db);
  }

  /// Descarga [track] y la incorpora a la biblioteca, dentro de la carpeta de
  /// [playlistId] si se indica (si no, cae en la bandeja como cualquier
  /// archivo suelto).
  ///
  /// [resolveFirst] pide la metadata definitiva antes de bajar nada. Hay que
  /// ponerlo a true siempre que [track] venga de `/search` o de expandir una
  /// playlist, porque ahí `artist` es el nombre del canal y no el artista
  /// real — y como los tags se escriben dentro del archivo, ese error
  /// sobrevive a un reescaneo.
  ///
  /// **El paso vive aquí y no en quien llama a propósito**: así ningún call
  /// site futuro puede saltárselo. Si el resolve falla, falla la descarga
  /// entera; nunca se continúa con metadata plana como respaldo.
  ///
  /// [onResolved] se dispara en cuanto el resolve tiene éxito, antes de bajar
  /// un solo byte, para que la cola pueda persistirlo: si la descarga falla y
  /// el trabajo se reintenta, el resolve ya no se repite.
  Future<DownloadResult> download(
    RemoteTrack track, {
    String? playlistId,
    bool resolveFirst = false,
    Future<void> Function(RemoteTrack resolved)? onResolved,
    ProgressCallback? onProgress,
    CancellationCheck? isCancelled,
  }) async {
    final rootUri = await _storage.getLibraryRootUri();
    if (rootUri == null) {
      throw const DownloadSourceException(
        DownloadSourceErrorKind.notConfigured,
        'Elige primero una carpeta de biblioteca en Ajustes',
      );
    }
    // Android revoca el permiso SAF de la carpeta al desinstalar la app —
    // siempre, incondicionalmente — pero la uri guardada puede sobrevivir a
    // una reinstalación si el Auto Backup de Android restauró
    // SharedPreferences (activado por defecto, ver MusicProvider.
    // refreshLibraryRootUri). Sin este chequeo, `resolvePlaylistFolder`/
    // `pasteLocalFile` más abajo lanzarían un SecurityException crudo que
    // la cola trataría como un error de extracción reintentable — inútil
    // para algo que ningún reintento (ni una búsqueda de reemplazo) puede
    // arreglar; hace falta volver a elegir la carpeta en Ajustes.
    if (!await _storage.hasValidPermission(rootUri)) {
      throw const DownloadSourceException(
        DownloadSourceErrorKind.notConfigured,
        'El permiso de la carpeta de biblioteca ya no es válido. Elige la carpeta de nuevo en Ajustes.',
      );
    }

    if (resolveFirst) {
      _throwIfCancelled(isCancelled);
      final source = track.sourceUrl.isNotEmpty
          ? track.sourceUrl
          : 'https://www.youtube.com/watch?v=${track.id}';
      // Sin try/catch: un fallo aquí debe propagarse tal cual, con su
      // DownloadSourceErrorKind intacto, para que la cola distinga entre
      // reintentar (red, IP bloqueada) y descartar (vídeo borrado).
      track = await _source.resolve(source);
      await onResolved?.call(track);
    }

    final tempDir = await getTemporaryDirectory();
    final tempPath = '${tempDir.path}/heardy_dl_${_sanitizeId(track.id)}.m4a';
    final tempFile = File(tempPath);

    try {
      // 1. Bytes.
      await _source.fetchAudio(
        track.id,
        tempPath,
        onProgress: onProgress,
        isCancelled: isCancelled,
      );
      _throwIfCancelled(isCancelled);

      // 2. Carátula, antes de escribir tags para poder empotrarla.
      final coverBytes = await _fetchCoverArt(track.thumbnailUrl, track.id);

      // 3. Tags dentro del archivo. Esto es lo que hace que el archivo sea
      // autodescriptivo en disco: si el usuario lo copia a otro reproductor,
      // o si un día borra la base de datos y reescanea, la metadata
      // sobrevive porque vive en el propio contenedor, no solo en SQLite.
      _tags.write(tempFile, title: track.title, artist: track.artist, album: track.album, cover: coverBytes);
      _throwIfCancelled(isCancelled);

      // 4. Carpeta destino.
      final String folderUri;
      final String? playlistName;
      if (playlistId != null) {
        final playlist = await _db.getPlaylistById(playlistId);
        playlistName = playlist?.name;
        folderUri = playlist == null
            ? rootUri
            : await _storage.resolvePlaylistFolder(rootUri, playlist.name);
      } else {
        playlistName = null;
        folderUri = rootUri;
      }

      // 5-6. Pegar. Se usa SIEMPRE la uri devuelta: ante una colisión de
      // nombre el proveedor de documentos renombra por su cuenta, así que
      // reconstruirla a mano daría una uri que no existe.
      final fileName = _fileNameFor(track.artist, track.title, track.id);
      final newFile = await _libraryStorage.pasteLocalFile(
        tempPath,
        folderUri,
        fileName,
        'audio/mp4',
      );
      final newUri = newFile.uri;

      // 7. Tamaño y mtime reales, tal como los verá el scanner. Después de
      // pegar, nunca antes: la mtime la fija el proveedor de documentos.
      final stat = await _libraryStorage.stat(newUri, isDir: false);
      if (stat == null) {
        throw const DownloadSourceException(
          DownloadSourceErrorKind.extraction,
          'El archivo se escribió pero no se pudo leer de vuelta',
        );
      }

      // 8. Identidad, con el mismo código que el scanner.
      final identity = await _identity.compute(
        uri: newUri,
        length: stat.length,
        ext: 'm4a',
        debugName: fileName,
      );

      // 9. ¿Ya la teníamos? Mismo audio = misma canción, aunque venga de otra
      // URL. Se borra el archivo recién pegado en vez de duplicar bytes: una
      // canción puede estar en varias playlists sin estar dos veces en disco.
      final existing = await _db.getSongByHash(identity.hash);
      if (existing != null) {
        try {
          await _libraryStorage.delete(newUri, isDir: false);
        } catch (e) {
          appLog('DownloadService: no se pudo borrar el duplicado $newUri: $e');
        }
        if (playlistId != null) {
          await _addToPlaylist(playlistId, existing.id);
          await _placeInPlaylistFolder(rootUri, existing.id, playlistId);
        }
        if (track.sourceUrl.isNotEmpty) {
          await _db.fillSongSourceUrlIfEmpty(existing.id, track.sourceUrl);
        }
        // La fila ya existía pero sin carátula (descargas anteriores a que
        // las miniaturas llegaran en JPEG): ésta es la ocasión de dársela.
        if (coverBytes != null && !await _hasArtwork(existing)) {
          final artPath = await saveCoverArt(existing.id, coverBytes);
          if (artPath.isNotEmpty) await _db.updateSongArtPath(existing.id, artPath);
        }
        return DownloadResult(DownloadOutcome.alreadyInLibrary, existing, track);
      }

      // 10. Carátula en el directorio privado, misma convención que
      // MetadataService._saveArtwork: un archivo por canción, nunca un blob.
      final artPath = coverBytes == null ? '' : await saveCoverArt(identity.hash, coverBytes);

      final song = Song(
        id: identity.hash,
        title: track.title,
        artist: track.artist,
        duration: track.durationSeconds,
        filePath: '',
        artPath: artPath,
        format: 'm4a',
        downloadDate: DateTime.now(),
        uri: newUri,
        fileHash: identity.hash,
        hashKind: identity.kind,
        fileSize: stat.length,
        modifiedAt: stat.lastModified,
        album: track.album ?? playlistName,
        sourceUrl: track.sourceUrl.isEmpty ? null : track.sourceUrl,
      );
      await _db.insertSong(song);
      if (playlistId != null) {
        await _addToPlaylist(playlistId, song.id);
      }

      // 12. Letras por adelantado, para que "ahora sonando" las tenga listas.
      // Nunca fatal: una descarga correcta no se convierte en fallida porque
      // LRCLIB esté caído.
      try {
        await LyricsService.instance.getLyrics(
          songId: song.id,
          title: song.title,
          artist: song.artist,
          durationSeconds: song.duration,
        );
      } catch (e) {
        appLog('DownloadService: no se pudieron precargar letras de ${song.title}: $e');
      }

      return DownloadResult(DownloadOutcome.inserted, song, track);
    } finally {
      // 11. El temporal no sobrevive a esta llamada pase lo que pase — mismo
      // patrón que MetadataService.extract.
      try {
        if (await tempFile.exists()) await tempFile.delete();
      } catch (_) {}
    }
  }

  /// Guarda en la biblioteca un .m4a que ya está en almacenamiento privado (un
  /// mix de Heardy Mixer) por el mismo camino que una descarga: copia temporal
  /// con tags, pegado en la carpeta de [playlistId] vía [LibraryStorage],
  /// identidad recalculada del archivo pegado, deduplicado por hash e inserción
  /// de una fila normal de `songs`. El original privado no se toca. Con
  /// [isMix] la fila queda marcada y esa marca viaja en el índice como en
  /// cualquier otra canción (el audio nunca lo sube Heardy).
  Future<DownloadResult> importPrivateAudio({
    required String sourcePath,
    required String title,
    required String artist,
    required int durationSeconds,
    required String playlistId,
    Uint8List? coverBytes,
    bool isMix = false,
  }) async {
    final rootUri = await _storage.getLibraryRootUri();
    if (rootUri == null || !await _storage.hasValidPermission(rootUri)) {
      throw const DownloadSourceException(
        DownloadSourceErrorKind.notConfigured,
        'Elige primero una carpeta de biblioteca en Ajustes',
      );
    }
    final playlist = await _db.getPlaylistById(playlistId);
    if (playlist == null) {
      throw const DownloadSourceException(DownloadSourceErrorKind.notFound, 'La playlist ya no existe');
    }
    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/heardy_import_${DateTime.now().microsecondsSinceEpoch}.m4a');
    final track = RemoteTrack(
      id: '',
      title: title,
      artist: artist,
      album: null,
      durationSeconds: durationSeconds,
      thumbnailUrl: '',
      sourceUrl: '',
    );
    try {
      await File(sourcePath).copy(tempFile.path);
      // Un mix lleva además el marcador de género: así quien reciba este archivo
      // por la hoja de compartir lo reconoce como mix. `createIfMissing` porque
      // el .m4a que deja MediaMuxer en Android no trae ningún `ilst`.
      _tags.write(
        tempFile,
        title: title,
        artist: artist,
        cover: coverBytes,
        genre: isMix ? heardyMixerGenreMarker : null,
        createIfMissing: isMix,
      );

      final folderUri = await _storage.resolvePlaylistFolder(rootUri, playlist.name);
      final pasted = await _pasteAndIdentify(
        localPath: tempFile.path,
        folderUri: folderUri,
        fileName: _fileNameFor(artist, title, 'mix'),
        mime: 'audio/mp4',
        ext: 'm4a',
      );
      final stat = pasted.stat;
      final identity = pasted.identity;
      final newUri = pasted.uri;

      final existing = await _absorbDuplicate(pasted, rootUri: rootUri, playlistId: playlistId, isMix: isMix);
      if (existing != null) return DownloadResult(DownloadOutcome.alreadyInLibrary, existing, track);

      final artPath = coverBytes == null ? '' : await saveCoverArt(identity.hash, coverBytes);
      final song = Song(
        id: identity.hash,
        title: title,
        artist: artist,
        duration: durationSeconds,
        filePath: '',
        artPath: artPath,
        format: 'm4a',
        downloadDate: DateTime.now(),
        uri: newUri,
        fileHash: identity.hash,
        hashKind: identity.kind,
        fileSize: stat.length,
        modifiedAt: stat.lastModified,
        album: playlist.name,
        isMix: isMix,
      );
      await _db.insertSong(song);
      await _addToPlaylist(playlistId, song.id);
      return DownloadResult(DownloadOutcome.inserted, song, track);
    } finally {
      try {
        if (await tempFile.exists()) await tempFile.delete();
      } catch (_) {}
    }
  }

  /// Pega el archivo local [localPath] en [folderUri] y calcula su identidad
  /// leyéndolo de vuelta, con el mismo código que usa el scanner. Se usa
  /// SIEMPRE la uri devuelta: ante una colisión de nombre el proveedor de
  /// documentos renombra por su cuenta.
  Future<_PastedAudio> _pasteAndIdentify({
    required String localPath,
    required String folderUri,
    required String fileName,
    required String mime,
    required String ext,
  }) async {
    final newFile = await _libraryStorage.pasteLocalFile(localPath, folderUri, fileName, mime);
    final stat = await _libraryStorage.stat(newFile.uri, isDir: false);
    if (stat == null) {
      throw const DownloadSourceException(
        DownloadSourceErrorKind.extraction,
        'El archivo se escribió pero no se pudo leer de vuelta',
      );
    }
    final identity = await _identity.compute(uri: newFile.uri, length: stat.length, ext: ext, debugName: fileName);
    return _PastedAudio(newFile.uri, newFile.name, stat, identity);
  }

  /// Si el audio recién pegado ya estaba en la biblioteca (mismo hash), borra la
  /// copia, lo añade a [playlistId] (colocando su archivo en esa carpeta) y lo
  /// marca como mix si [isMix]; devuelve la canción existente. Si no estaba,
  /// devuelve `null` y no toca nada.
  Future<Song?> _absorbDuplicate(
    _PastedAudio pasted, {
    required String rootUri,
    required String? playlistId,
    required bool isMix,
  }) async {
    final existing = await _db.getSongByHash(pasted.identity.hash);
    if (existing == null) return null;
    try {
      await _libraryStorage.delete(pasted.uri, isDir: false);
    } catch (e) {
      appLog('DownloadService: no se pudo borrar el duplicado (${e.runtimeType})');
    }
    if (playlistId != null) {
      await _addToPlaylist(playlistId, existing.id);
      await _placeInPlaylistFolder(rootUri, existing.id, playlistId);
    }
    if (isMix && !existing.isMix) await _db.markSongAsMix(existing.id);
    return existing.copyWith(isMix: existing.isMix || isMix);
  }

  /// Importa un archivo de audio que viene de fuera (la hoja de compartir de
  /// otra persona, otra app, otro dispositivo del usuario) como una canción
  /// corriente de la biblioteca, dentro de la carpeta de [playlistId] o, sin
  /// ella, en la raíz (la bandeja).
  ///
  /// [sourcePath] es un archivo LOCAL que sigue siendo de quien llama (este
  /// método no lo borra): una copia a caché de un `content://`, o el archivo
  /// elegido en el selector. [originalName] es el nombre que el usuario ve
  /// (la ruta temporal puede no tener extensión); sin él se usa la ruta.
  ///
  /// Nada de lo que viene de fuera se da por bueno: antes de parsear
  /// etiquetas se comprueba tamaño (máximo [maxBytes]), extensión y contenido,
  /// y el nombre con el que se escribe sale de las etiquetas o del nombre
  /// original pasado por [safeAudioFileName]. No lanza: todo termina en un
  /// [ExternalImportStatus]. Si el archivo trae el marcador de Heardy Mixer la
  /// fila queda con `isMix`; si el audio ya estaba (mismo hash) no se
  /// duplican bytes.
  Future<ExternalImportResult> importExternalAudio({
    required String sourcePath,
    String? playlistId,
    String? originalName,
    int maxBytes = maxExternalAudioBytes,
  }) async {
    final probe = probeExternalAudio(sourcePath, originalName: originalName, maxBytes: maxBytes);
    final failure = probe.failure;
    if (failure != null) return ExternalImportResult(failure);

    String? pastedUri;
    var registered = false;
    try {
      final rootUri = await _storage.getLibraryRootUri();
      if (rootUri == null || !await _storage.hasValidPermission(rootUri)) {
        return const ExternalImportResult(ExternalImportStatus.libraryNotConfigured);
      }
      Playlist? playlist;
      if (playlistId != null) {
        playlist = await _db.getPlaylistById(playlistId);
        if (playlist == null) return const ExternalImportResult(ExternalImportStatus.playlistMissing);
      }
      final folderUri = playlist == null ? rootUri : await _storage.resolvePlaylistFolder(rootUri, playlist.name);

      final pasted = await _pasteAndIdentify(
        localPath: sourcePath,
        folderUri: folderUri,
        fileName: probe.fileName,
        mime: probe.mime,
        ext: probe.ext,
      );
      pastedUri = pasted.uri;

      final existing = await _absorbDuplicate(pasted, rootUri: rootUri, playlistId: playlistId, isMix: probe.isMix);
      if (existing != null) {
        registered = true;
        return ExternalImportResult(ExternalImportStatus.alreadyInLibrary, song: existing, isMix: existing.isMix);
      }

      final meta = await MetadataService(storage: _libraryStorage).extract(
        uri: pasted.uri,
        fileName: pasted.name,
        songId: pasted.identity.hash,
        folderAlbum: playlist?.name,
      );
      final song = Song(
        id: pasted.identity.hash,
        title: meta.title,
        artist: meta.artist,
        duration: meta.durationSeconds,
        filePath: '',
        artPath: meta.artPath,
        format: probe.ext,
        downloadDate: DateTime.now(),
        uri: pasted.uri,
        fileHash: pasted.identity.hash,
        hashKind: pasted.identity.kind,
        fileSize: pasted.stat.length,
        modifiedAt: pasted.stat.lastModified,
        album: meta.album,
        isMix: probe.isMix,
      );
      await _db.insertSong(song);
      registered = true;
      if (playlistId != null) await _addToPlaylist(playlistId, song.id);
      return ExternalImportResult(ExternalImportStatus.imported, song: song, isMix: probe.isMix);
    } catch (e) {
      appLog('DownloadService: no se pudo importar un archivo externo (${e.runtimeType})');
      if (pastedUri != null && !registered) {
        try {
          await _libraryStorage.delete(pastedUri, isDir: false);
        } catch (_) {}
      }
      return const ExternalImportResult(ExternalImportStatus.failed);
    }
  }

  /// El audio ya estaba en la biblioteca (quizá suelto en la raíz o en otra
  /// carpeta): al asignarlo a [playlistId] su archivo único acaba en la carpeta
  /// de esa playlist, salvo que ya esté en la de alguna de sus playlists o
  /// suene ahora mismo. Nunca falla la descarga por esto.
  Future<void> _placeInPlaylistFolder(String rootUri, String songId, String playlistId) async {
    try {
      final playing = _playingSongId?.call();
      await _tidy.tidy(
        rootUri: rootUri,
        onlySongIds: {songId},
        preferredHome: {songId: playlistId},
        protectedSongIds: playing == null ? const {} : {playing},
      );
    } catch (e) {
      appLog('DownloadService: no se pudo ordenar la canción existente: $e');
    }
  }

  Future<void> _addToPlaylist(String playlistId, String songId) async {
    if (await _db.isSongInPlaylist(playlistId, songId)) return;
    final maxOrder = await _db.getMaxOrderForPlaylist(playlistId) ?? -1;
    await _db.addSongToPlaylist(playlistId, songId, maxOrder + 1);
  }

  void _throwIfCancelled(CancellationCheck? isCancelled) {
    if (isCancelled?.call() ?? false) {
      throw const DownloadSourceException(
        DownloadSourceErrorKind.cancelled,
        'Descarga cancelada',
      );
    }
  }

  Future<Uint8List?> _fetchCoverArt(String url, String videoId) async {
    if (coverArtCandidates(url, videoId).isEmpty) return null;
    final client = _clientFactory();
    try {
      return await fetchCoverArt(client, url, videoId);
    } finally {
      client.close();
    }
  }

  Future<bool> _hasArtwork(Song song) async =>
      song.artPath.isNotEmpty && await File(song.artPath).exists();

  /// "Artista - Título.m4a", legible desde un explorador de archivos, porque
  /// estos archivos son del usuario y va a verlos.
  String _fileNameFor(String rawArtist, String rawTitle, String fallbackId) {
    final artist = _sanitizeSegment(rawArtist);
    final title = _sanitizeSegment(rawTitle);
    final stem = artist.isEmpty ? title : '$artist - $title';
    final safeStem = stem.isEmpty ? _sanitizeId(fallbackId) : stem;
    // 120 caracteres deja margen bajo el límite de 255 bytes de la mayoría de
    // sistemas de archivos incluso con acentos en UTF-8.
    final clipped = safeStem.length > 120 ? safeStem.substring(0, 120).trim() : safeStem;
    return '$clipped.m4a';
  }

  String _sanitizeSegment(String value) {
    return value
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceAll(RegExp(r'\.+$'), '')
        .trim();
  }

  String _sanitizeId(String id) {
    final safe = id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    return safe.isEmpty ? 'pista' : safe;
  }
}

class _PastedAudio {
  const _PastedAudio(this.uri, this.name, this.stat, this.identity);
  final String uri;
  final String name;
  final LibraryEntry stat;
  final AudioIdentity identity;
}
