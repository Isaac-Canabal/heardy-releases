// Compartir un mix terminado como archivo de audio por la hoja de compartir del
// sistema: sin servidor, sin enlaces. Se comparte una COPIA etiquetada (título,
// artista, carátula y el marcador de Heardy Mixer) en el directorio temporal;
// el .m4a privado del mix no se toca.
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/mix_record.dart';
import '../app_log.dart';
import '../audio_tag_writer.dart';
import '../external_audio_import.dart';
import '../metadata_service.dart';
import 'mix_naming.dart';

/// Carpeta temporal propia: cada compartición usa una subcarpeta única para
/// poder llamar al archivo como el mix sin pisar a otro del mismo nombre.
const String kMixShareDirName = 'heardy_mix_share';

/// Lo que ya no se necesita se barre pasado este tiempo: la app receptora
/// puede leer el archivo con calma después de cerrar la hoja de compartir.
const Duration kMixShareKeep = Duration(days: 1);

/// Envía [path] a la hoja de compartir. Se inyecta para que las pruebas no
/// abran la del sistema.
typedef MixShareSender = Future<void> Function(String path, {required String title});

enum MixShareFailure {
  /// El .m4a privado del mix ya no está.
  missingFile,

  /// Cualquier otro fallo al preparar o abrir la hoja de compartir.
  failed,
}

/// Sin texto de la excepción original: la UI decide qué decir con [failure].
class MixShareException implements Exception {
  const MixShareException(this.failure);
  final MixShareFailure failure;

  @override
  String toString() => 'MixShareException(${failure.name})';
}

Future<void> _shareWithSystemSheet(String path, {required String title}) async {
  await SharePlus.instance.share(ShareParams(title: title, files: [XFile(path, mimeType: 'audio/mp4')]));
}

/// Copia el .m4a privado de [record] a un directorio temporal con el nombre
/// del mix, etiqueta la COPIA y devuelve su ruta. Barre antes lo de más de un
/// día. Lanza [MixShareException] si el archivo ya no existe.
///
/// Un fallo al escribir las etiquetas no impide compartir (el audio es el
/// mismo), pero el archivo llegaría sin marcador y quien lo reciba lo verá
/// como una canción corriente.
Future<String> prepareMixShareFile(
  MixRecord record, {
  Directory? tempDir,
  DateTime Function()? now,
  AudioTagWriter tagWriter = const AudioTagWriter(),
}) async {
  final source = File(record.filePath);
  if (!await source.exists()) throw const MixShareException(MixShareFailure.missingFile);

  final base = Directory('${(tempDir ?? await getTemporaryDirectory()).path}/$kMixShareDirName');
  await _sweepOldShares(base, now: now);
  final folder = Directory('${base.path}/${(now ?? DateTime.now)().microsecondsSinceEpoch}');
  await folder.create(recursive: true);
  try {
    final destination = File('${folder.path}/${safeAudioFileName(record.name, ext: 'm4a', fallback: kFallbackMixName)}');
    await source.copy(destination.path);
    final wrote = tagWriter.write(
      destination,
      title: record.name,
      artist: combinedMixArtist(record.artistA, record.artistB),
      cover: await _readCover(record.artPath),
      genre: heardyMixerGenreMarker,
      createIfMissing: true,
    );
    if (!wrote) appLog('MixShare: el archivo se comparte sin etiquetas ni marcador de mix');
    return destination.path;
  } catch (_) {
    try {
      await folder.delete(recursive: true);
    } catch (_) {}
    rethrow;
  }
}

/// Prepara y comparte el mix de [record]. Todo fallo, de preparar o de abrir la
/// hoja, sale como [MixShareException]; nunca otra excepción.
Future<void> shareMixFile(
  MixRecord record, {
  MixShareSender? send,
  Directory? tempDir,
  DateTime Function()? now,
}) async {
  try {
    final path = await prepareMixShareFile(record, tempDir: tempDir, now: now);
    await (send ?? _shareWithSystemSheet)(path, title: record.name);
  } on MixShareException {
    rethrow;
  } catch (e) {
    appLog('MixShare: no se pudo compartir el mix (${e.runtimeType})');
    throw const MixShareException(MixShareFailure.failed);
  }
}

Future<Uint8List?> _readCover(String artPath) async {
  if (artPath.isEmpty) return null;
  try {
    final art = File(artPath);
    if (!await art.exists() || !MetadataService.isReasonableArtwork(await art.length())) return null;
    return await art.readAsBytes();
  } catch (_) {
    return null;
  }
}

/// Barrido oportunista: un fallo aquí no debe impedir compartir el mix actual.
Future<void> _sweepOldShares(Directory base, {DateTime Function()? now}) async {
  try {
    if (!await base.exists()) return;
    final cutoff = (now ?? DateTime.now)().subtract(kMixShareKeep);
    await for (final entity in base.list()) {
      final stat = await entity.stat();
      if (stat.modified.isBefore(cutoff)) await entity.delete(recursive: true);
    }
  } catch (_) {}
}
