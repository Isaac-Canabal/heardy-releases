import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';

import 'app_log.dart';
import 'cover_art.dart';
import 'metadata_service.dart';
import 'mp4_chunk_offset_fix.dart';

/// Género con el que se marca un archivo hecho por Heardy Mixer. Va en `©gen`
/// y no en un átomo propio porque el escritor de `audio_metadata_reader`
/// reconstruye `ilst` entero y descarta cualquier átomo que no sea título,
/// artista, álbum, género, año, letra, carátula, pista o disco.
const String heardyMixerGenreMarker = 'Heardy Mixer';

/// ¿Alguno de [genres] es el marcador de un mix de Heardy Mixer?
bool hasHeardyMixGenre(Iterable<String> genres) => genres.any((g) => g.trim() == heardyMixerGenreMarker);

/// Lee, sin lanzar nunca, si [path] es un `.m4a` marcado como mix de Heardy
/// Mixer. `false` ante cualquier problema: archivo ausente, vacío, mayor que
/// [maxBytes], sin `ftyp` o con etiquetas que la librería no sabe interpretar.
bool readHeardyMixMarker(String path, {int maxBytes = MetadataService.maxTagReadBytes}) {
  try {
    final file = File(path);
    final length = file.lengthSync();
    if (length < 12 || length > maxBytes) return false;
    final reader = file.openSync();
    final Uint8List head;
    try {
      head = reader.readSync(12);
    } finally {
      reader.closeSync();
    }
    if (String.fromCharCodes(head.sublist(4, 8)) != 'ftyp') return false;
    return hasHeardyMixGenre(readMetadata(file).genres);
  } catch (_) {
    return false;
  }
}

/// Escribe etiquetas dentro de un `.m4a` local: título, artista, álbum,
/// género y carátula, y repara `stco` porque el escritor de la librería
/// agranda `moov` sin recalcularlo (ver `mp4_chunk_offset_fix.dart`).
///
/// Nunca lanza: si algo falla devuelve `false` y deja el archivo exactamente
/// como estaba. La metadata sigue viviendo en la fila de `songs`; solo se pierde
/// que el archivo se describa a sí mismo.
class AudioTagWriter {
  const AudioTagWriter();

  /// El escritor de la librería solo reescribe un `ilst` que ya existe. Un
  /// archivo sin él (el que deja MediaMuxer en Android) no recibiría nada, así
  /// que con [createIfMissing] se le añade antes un `udta/meta/ilst` vacío.
  /// Sin [createIfMissing] un archivo sin `ilst` se deja intacto.
  bool write(
    File file, {
    required String title,
    required String artist,
    String? album,
    Uint8List? cover,
    String? genre,
    bool createIfMissing = false,
  }) {
    Uint8List? original;
    try {
      if (file.lengthSync() > maxMp4RepairBytes) return false;
      original = file.readAsBytesSync();
      var current = original;
      if (!_hasIlst(current)) {
        if (!createIfMissing) return false;
        final withBox = _withEmptyMetadataBox(current);
        if (withBox == null) return false;
        file.writeAsBytesSync(withBox);
        repairMp4ChunkOffsetsAfterTagWrite(file, original);
        current = file.readAsBytesSync();
      }

      updateMetadata(file, (metadata) {
        metadata.setTitle(title);
        metadata.setArtist(artist);
        if (album != null) metadata.setAlbum(album);
        if (genre != null) metadata.setGenres([genre]);
        if (cover != null) {
          metadata.setPictures([Picture(cover, mimeForImage(cover), PictureType.coverFront)]);
        }
      });

      repairMp4ChunkOffsetsAfterTagWrite(file, current);
      return true;
    } catch (e) {
      appLog('AudioTagWriter: no se pudieron escribir tags en ${file.path} (${e.runtimeType})');
      if (original != null) {
        try {
          file.writeAsBytesSync(original);
        } catch (_) {}
      }
      return false;
    }
  }
}

class _Box {
  _Box(this.type, this.start, this.size);
  final String type;
  final int start;
  final int size;
  int get end => start + size;
}

/// Cajas hijas directas entre [start] y [end]; se detiene ante un tamaño que
/// no cabe (0 y 1 significan "hasta el final" y "64 bits": no se soportan).
List<_Box> _children(Uint8List bytes, int start, int end) {
  final out = <_Box>[];
  final data = ByteData.sublistView(bytes);
  var offset = start;
  while (offset + 8 <= end) {
    final size = data.getUint32(offset);
    if (size < 8 || offset + size > end) break;
    out.add(_Box(String.fromCharCodes(bytes.sublist(offset + 4, offset + 8)), offset, size));
    offset += size;
  }
  return out;
}

_Box? _moov(Uint8List bytes) {
  for (final box in _children(bytes, 0, bytes.length)) {
    if (box.type == 'moov') return box;
  }
  return null;
}

bool _hasIlst(Uint8List bytes) {
  final moov = _moov(bytes);
  if (moov == null) return false;
  return _containsIlst(bytes, moov.start + 8, moov.end, 0);
}

bool _containsIlst(Uint8List bytes, int start, int end, int depth) {
  if (depth > 4) return false;
  for (final box in _children(bytes, start, end)) {
    if (box.type == 'ilst') return true;
    if (box.type == 'udta' && _containsIlst(bytes, box.start + 8, box.end, depth + 1)) return true;
    // `meta` lleva 4 bytes de versión y flags antes de sus hijos, igual que
    // asume el escritor de la librería.
    if (box.type == 'meta' && _containsIlst(bytes, box.start + 12, box.end, depth + 1)) return true;
  }
  return false;
}

Uint8List _u32(int value) =>
    Uint8List.fromList([(value >> 24) & 0xFF, (value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF]);

Uint8List _boxOf(String type, List<int> payload) =>
    Uint8List.fromList([..._u32(8 + payload.length), ...type.codeUnits, ...payload]);

/// [bytes] con un `udta/meta/hdlr/ilst` vacío al final de `moov` y el tamaño
/// de `moov` ajustado; `null` si no hay un `moov` normal que ampliar.
Uint8List? _withEmptyMetadataBox(Uint8List bytes) {
  final moov = _moov(bytes);
  if (moov == null) return null;
  final hdlrPayload = Uint8List(25)..setRange(8, 12, 'mdir'.codeUnits);
  final udta = _boxOf('udta', _boxOf('meta', [..._u32(0), ..._boxOf('hdlr', hdlrPayload), ..._boxOf('ilst', const [])]));
  final newMoovSize = moov.size + udta.length;
  if (newMoovSize > 0xFFFFFFFF) return null;
  final out = BytesBuilder(copy: false)
    ..add(bytes.sublist(0, moov.start))
    ..add(_u32(newMoovSize))
    ..add(bytes.sublist(moov.start + 4, moov.end))
    ..add(udta)
    ..add(bytes.sublist(moov.end));
  return out.toBytes();
}
