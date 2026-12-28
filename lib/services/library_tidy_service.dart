import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/playlist.dart';
import '../models/song.dart';
import 'app_log.dart';
import 'database_helper.dart';
import 'folder_sync_format.dart' show folderSyncRootDirName;
import 'library_storage.dart';
import 'library_tidy_logic.dart';
import 'storage_service.dart';

/// Serializa lo que reescribe dónde viven los archivos de la biblioteca (el
/// escaneo y el ordenamiento): si corrieran a la vez, el escaneo vería un
/// archivo a medio mover y le pondría la uri vieja.
class LibraryMaintenanceLock {
  static Future<void> _tail = Future<void>.value();

  static Future<T> run<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}

class LibraryTidyReport {
  final int moved;
  final int failed;

  /// Canciones que no se tocaron a propósito: en reproducción, ausentes, sin
  /// playlist con carpeta, ya bien colocadas o que el listado no encontró.
  final int skipped;

  /// `true` si no se pudo listar la carpeta de biblioteca o alguna subcarpeta:
  /// el resultado es parcial aunque no haya habido movimientos fallidos.
  final bool incomplete;

  const LibraryTidyReport({
    this.moved = 0,
    this.failed = 0,
    this.skipped = 0,
    this.incomplete = false,
  });

  bool get completedCleanly => failed == 0 && !incomplete;
}

/// Mueve los archivos de las canciones a la carpeta de su playlist (CLAUDE.md,
/// "Local library"). Sólo mueve, nunca borra audio: el origen desaparece
/// únicamente cuando [LibraryStorage.moveFile] verificó el destino. La
/// pertenencia a playlists no se toca; la fila de la canción sólo cambia de
/// `uri`, tamaño y fecha, que es lo que el escáner también reconciliaría.
class LibraryTidyService {
  /// Bandera de la pasada única que ordena lo que ya estaba suelto al
  /// instalar la versión que introdujo esta regla.
  static const String initialTidyDoneKey = 'library_tidy_initial_done';

  final LibraryStorage _storage;
  final StorageService _storageService;
  final DatabaseHelper _db;

  LibraryTidyService({
    LibraryStorage? storage,
    StorageService? storageService,
    DatabaseHelper? db,
  })  : _storage = storage ?? defaultLibraryStorage(),
        _storageService = storageService ?? StorageService(storage: storage),
        _db = db ?? DatabaseHelper.instance;

  /// La pasada única de la primera ejecución tras actualizar. `null` si ya se
  /// hizo. La bandera sólo se fija si la pasada terminó sin fallos ni listados
  /// incompletos (omitir la canción en reproducción o una ausente no cuenta),
  /// así que un fallo se reintenta en el siguiente arranque.
  Future<LibraryTidyReport?> runInitialTidy({
    required String rootUri,
    Set<String> protectedSongIds = const {},
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(initialTidyDoneKey) ?? false) return null;
    final report = await tidy(rootUri: rootUri, protectedSongIds: protectedSongIds);
    if (report.completedCleanly) await prefs.setBool(initialTidyDoneKey, true);
    return report;
  }

  /// Ordena [onlySongIds] (o toda la biblioteca). [preferredHome] indica, por
  /// canción, la playlist cuya carpeta debe recibirla si pertenece a varias y
  /// aún no está en ninguna de ellas.
  Future<LibraryTidyReport> tidy({
    required String rootUri,
    Set<String>? onlySongIds,
    Map<String, String> preferredHome = const {},
    Set<String> protectedSongIds = const {},
  }) {
    return LibraryMaintenanceLock.run(() async {
      try {
        return await _tidy(rootUri, onlySongIds, preferredHome, protectedSongIds);
      } catch (e) {
        appLog('LibraryTidyService: ordenamiento interrumpido: $e');
        return const LibraryTidyReport(incomplete: true);
      }
    });
  }

  Future<LibraryTidyReport> _tidy(
    String rootUri,
    Set<String>? onlySongIds,
    Map<String, String> preferredHome,
    Set<String> protectedSongIds,
  ) async {
    final songs = (await _db.getSongs())
        .where((s) => onlySongIds == null || onlySongIds.contains(s.id))
        .toList();
    if (songs.isEmpty) return const LibraryTidyReport();
    final playlists = await _db.getPlaylists();
    final membership = await _db.getPlaylistIdsBySong();

    final listing = await _listLibrary(rootUri);
    if (listing == null) return const LibraryTidyReport(incomplete: true);

    final plan = planLibraryTidy(
      songs: [for (final s in songs) TidySong(id: s.id, uri: s.uri, missing: s.missing)],
      playlists: [
        for (final p in playlists)
          TidyPlaylist(id: p.id, name: p.name, creationDate: p.creationDate, isOnline: p.isOnline),
      ],
      playlistIdsBySong: membership,
      locationByUri: listing.locations,
      folderNameFor: StorageService.sanitizeFolderName,
      protectedSongIds: protectedSongIds,
      preferredHome: preferredHome,
      onlySongIds: onlySongIds,
    );

    final songsById = {for (final s in songs) s.id: s};
    final playlistsById = {for (final p in playlists) p.id: p};
    final folderUriByPlaylist = <String, String>{};
    var moved = 0, failed = 0;
    for (final move in plan.moves) {
      try {
        final destUri = folderUriByPlaylist[move.toPlaylistId] ??=
            await _resolveFolder(rootUri, playlistsById[move.toPlaylistId]!);
        await _applyMove(move, destUri, songsById[move.songId]!);
        moved++;
      } catch (e) {
        failed++;
        appLog('LibraryTidyService: no se pudo mover una canción: $e');
      }
    }

    final skipped = plan.skipped.values.fold<int>(0, (a, b) => a + b);
    return LibraryTidyReport(
      moved: moved,
      failed: failed,
      skipped: skipped,
      incomplete: listing.incomplete,
    );
  }

  Future<String> _resolveFolder(String rootUri, Playlist playlist) =>
      _storageService.resolvePlaylistFolder(rootUri, playlist.name);

  Future<void> _applyMove(TidyMove move, String destDirUri, Song song) async {
    final result = await _storage.moveFile(
      uri: move.fromUri,
      name: move.fileName,
      parentUri: move.fromParentUri,
      destDirUri: destDirUri,
    );
    // Tamaño y fecha tal como los verá el escáner: se leen después de mover.
    final stat = await _storage.stat(result.uri, isDir: false);
    await _db.touchSongFound(
      song.id,
      uri: result.uri,
      fileSize: stat?.length ?? song.fileSize ?? 0,
      modifiedAt: stat?.lastModified ?? song.modifiedAt ?? 0,
    );
  }

  /// Lista la raíz y cada carpeta de primer nivel una sola vez (el escáner no
  /// admite más niveles). `null` si la raíz no se pudo listar.
  Future<({Map<String, TidyLocation> locations, bool incomplete})?> _listLibrary(
    String rootUri,
  ) async {
    final locations = <String, TidyLocation>{};
    var incomplete = false;
    final List<LibraryEntry> rootChildren;
    try {
      rootChildren = await _storage.list(rootUri);
    } catch (e) {
      appLog('LibraryTidyService: no se pudo listar la biblioteca: $e');
      return null;
    }
    for (final entry in rootChildren) {
      if (entry.isDir) {
        if (entry.name.toLowerCase() == folderSyncRootDirName) continue;
        try {
          for (final file in await _storage.list(entry.uri)) {
            if (file.isDir) continue;
            locations[file.uri] = TidyLocation(
              fileUri: file.uri,
              fileName: file.name,
              parentUri: entry.uri,
              parentName: entry.name,
              parentIsRoot: false,
            );
          }
        } catch (e) {
          incomplete = true;
          appLog('LibraryTidyService: no se pudo listar una carpeta: $e');
        }
      } else {
        locations[entry.uri] = TidyLocation(
          fileUri: entry.uri,
          fileName: entry.name,
          parentUri: rootUri,
          parentName: '',
          parentIsRoot: true,
        );
      }
    }
    return (locations: locations, incomplete: incomplete);
  }
}
