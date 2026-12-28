import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';

import '../models/song.dart';
import 'audio_identity.dart';
import 'audio_tag_writer.dart';
import 'metadata_service.dart';

/// Tope de tamaño de un archivo de audio que llega de fuera. Un mix de varios
/// minutos a AAC 192 kbps pesa unos 15 MB; 100 MB deja margen de sobra para una
/// canción larga y corta de raíz lo que no es música.
const int maxExternalAudioBytes = 100 * 1024 * 1024;

/// Qué pasó al importar un archivo externo. Nunca lleva texto de excepciones:
/// la UI decide qué decir con cada valor.
enum ExternalImportStatus {
  /// Canción nueva: archivo escrito y fila creada.
  imported,

  /// El mismo audio ya estaba en la biblioteca: no se duplicaron bytes y solo
  /// se añadió a la playlist destino si faltaba.
  alreadyInLibrary,

  /// No hay carpeta de biblioteca elegida, o su permiso ya no es válido.
  libraryNotConfigured,

  /// La playlist destino ya no existe.
  playlistMissing,

  /// La ruta no existe o no es un archivo.
  notFound,

  /// Pasa del tope de tamaño.
  tooLarge,

  /// Ni la extensión ni el contenido son de un .m4a/.mp4/.mp3, o no cuadran entre sí.
  unsupportedType,

  /// Parece audio pero está vacío, cortado o corrupto.
  unreadable,

  /// Falló al escribir en la biblioteca.
  failed,
}

class ExternalImportResult {
  const ExternalImportResult(this.status, {this.song, this.isMix = false});

  final ExternalImportStatus status;

  /// La canción resultante (nueva o la que ya existía); `null` si falló.
  final Song? song;

  /// El archivo traía el marcador de Heardy Mixer.
  final bool isMix;

  bool get succeeded => status == ExternalImportStatus.imported || status == ExternalImportStatus.alreadyInLibrary;
}

enum ExternalAudioKind { m4a, mp3 }

/// Lo que se sabe de un archivo externo tras validarlo, o [failure] si no pasa.
class ExternalAudioProbe {
  const ExternalAudioProbe.failed(this.failure)
      : kind = null,
        isMix = false,
        fileName = '';
  const ExternalAudioProbe.ok({required ExternalAudioKind this.kind, required this.isMix, required this.fileName})
      : failure = null;

  final ExternalImportStatus? failure;
  final ExternalAudioKind? kind;
  final bool isMix;

  /// Nombre ya saneado, con la extensión que corresponde al contenido.
  final String fileName;

  String get ext => kind == ExternalAudioKind.mp3 ? 'mp3' : 'm4a';
  String get mime => kind == ExternalAudioKind.mp3 ? 'audio/mpeg' : 'audio/mp4';
}

const Set<String> _m4aExtensions = {'m4a', 'mp4'};

/// Valida [path] antes de que nadie parsee sus etiquetas: es un archivo normal,
/// no pasa de [maxBytes], su extensión (la de [originalName], o la de la ruta)
/// es m4a/mp4/mp3 y su contenido (`ftyp`, ID3 o sincronía MPEG) cuadra con ella.
/// Solo entonces lee las etiquetas, y que la librería las lea sin error cuenta
/// como "no está cortado ni corrupto". No lanza nunca.
ExternalAudioProbe probeExternalAudio(
  String path, {
  String? originalName,
  int maxBytes = maxExternalAudioBytes,
}) {
  try {
    if (FileSystemEntity.typeSync(path, followLinks: false) != FileSystemEntityType.file) {
      return const ExternalAudioProbe.failed(ExternalImportStatus.notFound);
    }
    final file = File(path);
    final length = file.lengthSync();
    if (length > maxBytes) return const ExternalAudioProbe.failed(ExternalImportStatus.tooLarge);

    final displayName = _lastSegment(originalName ?? path);
    final ext = AudioIdentityService.extensionOf(displayName);
    if (!AudioIdentityService.audioExtensions.contains(ext)) {
      return const ExternalAudioProbe.failed(ExternalImportStatus.unsupportedType);
    }
    if (length == 0) return const ExternalAudioProbe.failed(ExternalImportStatus.unreadable);

    final head = _readHead(file);
    final ExternalAudioKind kind;
    if (head.length >= 12 && String.fromCharCodes(head.sublist(4, 8)) == 'ftyp') {
      kind = ExternalAudioKind.m4a;
    } else if (_looksLikeMp3(head)) {
      kind = ExternalAudioKind.mp3;
    } else {
      return const ExternalAudioProbe.failed(ExternalImportStatus.unsupportedType);
    }
    final extIsM4a = _m4aExtensions.contains(ext);
    if ((kind == ExternalAudioKind.m4a) != extIsM4a) {
      return const ExternalAudioProbe.failed(ExternalImportStatus.unsupportedType);
    }

    final AudioMetadata tags;
    try {
      tags = readMetadata(file);
    } catch (_) {
      return const ExternalAudioProbe.failed(ExternalImportStatus.unreadable);
    }
    // La librería se salta las cajas que no conoce sin quejarse: un `ftyp`
    // seguido de basura "se lee" sin error, pero un m4a de verdad siempre trae
    // `mvhd` y por tanto duración.
    if (kind == ExternalAudioKind.m4a && tags.duration == null) {
      return const ExternalAudioProbe.failed(ExternalImportStatus.unreadable);
    }

    final isMix = kind == ExternalAudioKind.m4a && hasHeardyMixGenre(tags.genres);
    final fileExt = kind == ExternalAudioKind.mp3 ? 'mp3' : 'm4a';
    return ExternalAudioProbe.ok(
      kind: kind,
      isMix: isMix,
      fileName: safeAudioFileName(_stemFor(tags, displayName), ext: fileExt, fallback: 'Audio recibido'),
    );
  } catch (_) {
    return const ExternalAudioProbe.failed(ExternalImportStatus.unreadable);
  }
}

/// "Artista - Título" si las etiquetas lo dicen; si no, el nombre original sin
/// extensión.
String _stemFor(AudioMetadata tags, String displayName) {
  final title = _clip(tags.title);
  final artist = _clip(tags.artist);
  if (title != null) return artist == null ? title : '$artist - $title';
  final dot = displayName.lastIndexOf('.');
  return dot <= 0 ? displayName : displayName.substring(0, dot);
}

String? _clip(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  final runes = trimmed.runes;
  return runes.length > MetadataService.maxTagTextLength
      ? String.fromCharCodes(runes.take(MetadataService.maxTagTextLength))
      : trimmed;
}

String _lastSegment(String path) => path.split(RegExp(r'[\\/]')).last;

Uint8List _readHead(File file) {
  final reader = file.openSync();
  try {
    return reader.readSync(12);
  } finally {
    reader.closeSync();
  }
}

bool _looksLikeMp3(Uint8List head) {
  if (head.length >= 3 && head[0] == 0x49 && head[1] == 0x44 && head[2] == 0x33) return true;
  if (head.length < 2 || head[0] != 0xFF || (head[1] & 0xE0) != 0xE0) return false;
  // Versión 01 y capa 00 están reservadas.
  return ((head[1] >> 3) & 3) != 1 && ((head[1] >> 1) & 3) != 0;
}

final RegExp _forbiddenNameChars = RegExp(r'[<>:"/\\|?*\x00-\x1F]');
final RegExp _windowsDeviceName = RegExp(r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$', caseSensitive: false);

/// Un nombre de archivo seguro para escribir en la biblioteca a partir de un
/// texto que viene de fuera: sin separadores de ruta, sin caracteres reservados
/// ni de control, sin puntos ni espacios en los extremos, sin los nombres de
/// dispositivo de Windows (CON, NUL…) y con un largo acotado. Si no queda nada
/// usa [fallback].
String safeAudioFileName(String raw, {required String ext, String fallback = 'Audio'}) {
  var stem = raw
      .replaceAll(_forbiddenNameChars, '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s.]+|[\s.]+$'), '');
  // 120 caracteres deja margen bajo el límite de 255 bytes de la mayoría de
  // sistemas de archivos incluso con acentos en UTF-8.
  if (stem.runes.length > 120) {
    stem = String.fromCharCodes(stem.runes.take(120)).replaceAll(RegExp(r'[\s.]+$'), '');
  }
  if (stem.isEmpty) stem = fallback;
  if (_windowsDeviceName.hasMatch(stem.split('.').first)) stem = '_$stem';
  return '$stem.$ext';
}
