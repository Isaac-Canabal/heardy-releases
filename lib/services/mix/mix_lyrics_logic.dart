import '../../models/mix_record.dart';
import '../app_log.dart';

/// De dónde sale la letra de un lado del mix: [id] es `Song.id` (biblioteca) o
/// el id de vídeo (búsqueda), y sirve de clave de caché de la letra.
class MixLyricSource {
  final String id;
  final String title;
  final String artist;
  const MixLyricSource({required this.id, required this.title, required this.artist});
}

class MixLyricSources {
  final MixLyricSource a;
  final MixLyricSource b;
  const MixLyricSources({required this.a, required this.b});
}

const _extraKeys = (
  aId: 'mixLyricsAId',
  aTitle: 'mixLyricsATitle',
  aArtist: 'mixLyricsAArtist',
  bId: 'mixLyricsBId',
  bTitle: 'mixLyricsBTitle',
  bArtist: 'mixLyricsBArtist',
);

MixLyricSource? _sourceOf(String? id, String title, String artist) {
  if (id == null || id.isEmpty || title.trim().isEmpty) return null;
  return MixLyricSource(id: id, title: title, artist: artist);
}

/// `null` si no se conoce el origen de alguno de los dos lados: entonces las
/// letras se comportan como las de cualquier canción.
MixLyricSources? mixLyricSourcesFromRecord(MixRecord r) {
  final a = _sourceOf(r.songAId ?? r.remoteAId, r.titleA, r.artistA);
  final b = _sourceOf(r.songBId ?? r.remoteBId, r.titleB, r.artistB);
  if (a == null || b == null) return null;
  return MixLyricSources(a: a, b: b);
}

/// Los orígenes viajan en los extras del `MediaItem` como cadenas planas para
/// no depender de que los mapas anidados atraviesen el canal de audio_service.
Map<String, dynamic> mixLyricSourcesExtras(MixRecord r) {
  final s = mixLyricSourcesFromRecord(r);
  if (s == null) return const {};
  return {
    _extraKeys.aId: s.a.id,
    _extraKeys.aTitle: s.a.title,
    _extraKeys.aArtist: s.a.artist,
    _extraKeys.bId: s.b.id,
    _extraKeys.bTitle: s.b.title,
    _extraKeys.bArtist: s.b.artist,
  };
}

MixLyricSources? mixLyricSourcesFromExtras(Map<String, dynamic>? extras) {
  if (extras == null) return null;
  String? text(String key) => extras[key] is String ? extras[key] as String : null;
  final a = _sourceOf(text(_extraKeys.aId), text(_extraKeys.aTitle) ?? '', text(_extraKeys.aArtist) ?? '');
  final b = _sourceOf(text(_extraKeys.bId), text(_extraKeys.bTitle) ?? '', text(_extraKeys.bArtist) ?? '');
  if (a == null || b == null) return null;
  return MixLyricSources(a: a, b: b);
}

/// Resuelve los dos orígenes del elemento que suena, o `null` si no es un mix
/// con orígenes conocidos. Un mix efímero (`mix:<id>`) los trae en los extras o
/// se busca por `mixId`; una canción de la biblioteca es un mix si algún
/// registro la tiene como `savedSongId`. Un fallo de la base de datos deja la
/// letra normal.
Future<MixLyricSources?> resolveMixLyricSources({
  required String itemId,
  required Map<String, dynamic>? extras,
  required Future<MixRecord?> Function(String mixId) byMixId,
  required Future<MixRecord?> Function(String songId) bySavedSongId,
}) async {
  final fromExtras = mixLyricSourcesFromExtras(extras);
  if (fromExtras != null) return fromExtras;
  try {
    final mixId = extras?['mixId'];
    final MixRecord? record;
    if (mixId is String && mixId.isNotEmpty) {
      record = await byMixId(mixId);
    } else if (itemId.startsWith('mix:')) {
      record = await byMixId(itemId.substring(4));
    } else {
      record = await bySavedSongId(itemId);
    }
    return record == null ? null : mixLyricSourcesFromRecord(record);
  } catch (e) {
    appLog('Error buscando los orígenes del mix para la letra: $e');
    return null;
  }
}

String mixLyricSourceLabel(MixLyricSource s) => s.artist.trim().isEmpty ? s.title : '${s.title} — ${s.artist}';

final _lineTimeTags = RegExp(r'^(\s*\[\d+:\d+(?:\.\d+)?\])+');
final _wordTimeTags = RegExp(r'<\d+:\d+(?:\.\d+)?>');
final _metadataLine = RegExp(r'^\s*\[[A-Za-z]+:[^\]]*\]\s*$');

/// La letra tal cual se lee, sin marcas de tiempo: los dos paneles del mix son
/// estáticos porque la línea de tiempo del mix no se guarda, así que una marca
/// de tiempo de la canción original no dice nada sobre lo que suena.
List<String> plainLyricLines(String raw) {
  final lines = <String>[];
  for (final line in raw.split(RegExp(r'\r?\n'))) {
    if (_metadataLine.hasMatch(line)) continue;
    final text = line.replaceFirst(_lineTimeTags, '').replaceAll(_wordTimeTags, '').trim();
    if (text.isEmpty && (lines.isEmpty || lines.last.isEmpty)) continue;
    lines.add(text);
  }
  while (lines.isNotEmpty && lines.last.isEmpty) {
    lines.removeLast();
  }
  return lines;
}
