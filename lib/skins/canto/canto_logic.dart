import 'dart:math' as math;

import '../../models/remote_track_record.dart';
import '../../models/song.dart';
import 'canto_options.dart';

/// Una canción en un estante: del dispositivo o de una playlist online.
class SpineItem {
  final String id, title, artist, artPath;
  final String? artUrl;
  final int seconds;
  final Song? song;

  const SpineItem({
    required this.id,
    required this.title,
    required this.artist,
    required this.seconds,
    this.artPath = '',
    this.artUrl,
    this.song,
  });

  SpineItem.of(Song s)
      : this(id: s.id, title: s.title, artist: s.artist, seconds: s.duration, artPath: s.artPath, song: s);

  SpineItem.remote(RemoteTrackRecord t)
      : this(id: t.videoId, title: t.title, artist: t.artist ?? '', seconds: t.durationSeconds ?? 0, artUrl: t.thumbnailUrl);

  String get spineTitle => spineTitleOf(title, artist);

  @override
  bool operator ==(Object other) =>
      other is SpineItem &&
      other.id == id &&
      other.title == title &&
      other.artist == artist &&
      other.seconds == seconds &&
      other.artPath == artPath &&
      other.artUrl == artUrl &&
      other.song?.missing == song?.missing;

  @override
  int get hashCode => Object.hash(id, title, artist, seconds, artPath, artUrl);
}

final _noise = RegExp(
  r'\s*[\(\[\{][^\)\]\}]*\b(official|oficial|video\s*clip|videoclip|lyrics?|letra|audio|visuali[sz]er|visualizador|'
  r'remaster(ed|izado)?|hd|hq|4k|m/?v|video)\b[^\)\]\}]*[\)\]\}]',
  caseSensitive: false,
);
final _loose = RegExp(
  r'\s*[-–|]\s*(official (music |lyric )?video|video oficial|audio oficial|official audio|lyric video|lyrics|letra|videoclip oficial)\s*$',
  caseSensitive: false,
);

/// El título como se rotula en el lomo: sin «(Video oficial)» ni el artista
/// repetido delante. Sólo se ve ahí; en el resto de la app va entero.
String spineTitleOf(String title, String artist) {
  var t = title.replaceAll(_noise, '').replaceAll(_loose, '').replaceAll(RegExp(r'\s+'), ' ').trim();
  final a = artist.trim();
  if (a.isNotEmpty && t.length > a.length && t.toLowerCase().startsWith(a.toLowerCase())) {
    final rest = RegExp(r'^\s*[-–—:|]\s*(.+)$').firstMatch(t.substring(a.length));
    if (rest != null) t = rest.group(1)!;
  }
  return t.isEmpty ? title.trim() : t;
}

double durationLevel(int seconds) => ((seconds - 125) / 290).clamp(0.0, 1.0);

/// Escala logarítmica: una canción muy repetida no aplasta a las demás.
double playsLevel(int plays, int most) => most <= 0 ? 0 : (math.log(1 + plays) / math.log(1 + most)).clamp(0.0, 1.0);

int stableHash(String s) {
  var h = 7;
  for (final c in s.codeUnits) {
    h = (h * 31 + c) & 0x3fffffff;
  }
  return h;
}

/// Medidas y orden de los lomos de un estante con las opciones elegidas.
class SpineMetrics {
  final CantoLook look;
  final Map<String, int> plays;
  final int mostPlays;

  /// Escritorio: estantes algo más altos.
  final double scale;

  SpineMetrics(this.look, this.plays, {this.scale = 1})
      : mostPlays = plays.isEmpty ? 0 : plays.values.reduce(math.max);

  double levelOfPlays(SpineItem s) => playsLevel(plays[s.id] ?? 0, mostPlays);

  double width(SpineItem s) {
    final d = look.density;
    final level = switch (look.widthBy) {
      CantoWidthBy.duracion => durationLevel(s.seconds),
      CantoWidthBy.escuchas => levelOfPlays(s),
      CantoWidthBy.igual => .3,
    };
    return ((d.minWidth + (d.maxWidth - d.minWidth) * level) * scale).roundToDouble();
  }

  double height(SpineItem s) {
    final level = switch (look.heightBy) {
      CantoHeightBy.duracion => durationLevel(s.seconds),
      CantoHeightBy.escuchas => levelOfPlays(s),
      CantoHeightBy.igual => .3,
    };
    return (look.density.height * scale * (.8 + .2 * level)).roundToDouble();
  }

  double get shelfHeight => look.heightBy == CantoHeightBy.igual
      ? (look.density.height * scale * .86).roundToDouble()
      : look.density.height * scale;
}

String _fold(String s) {
  const from = 'áàäâãéèëêíìïîóòöôõúùüûñç', to = 'aaaaaeeeeiiiiooooouuuunc';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = from.indexOf(c);
    b.write(i < 0 ? c : to[i]);
  }
  return b.toString().replaceFirst(RegExp(r'^[^a-z0-9]+'), '');
}

/// No toca el orden guardado: sólo cómo se muestra el estante.
List<SpineItem> orderSpines(List<SpineItem> items, CantoOrder order) {
  if (order == CantoOrder.mano) return items;
  final keyed = [
    for (final (i, s) in items.indexed)
      (i, order == CantoOrder.artista ? '${_fold(s.artist)}\u0000${_fold(s.spineTitle)}' : _fold(s.spineTitle), s),
  ];
  keyed.sort((a, b) {
    final c = order == CantoOrder.duracion ? a.$3.seconds.compareTo(b.$3.seconds) : a.$2.compareTo(b.$2);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final k in keyed) k.$3];
}

/// Dónde empieza cada letra en una lista ya ordenada; '#' junta lo que no
/// empieza por letra latina.
List<(String, int)> letterJumps(List<String> sorted) {
  final jumps = <(String, int)>[];
  for (final (i, s) in sorted.indexed) {
    final f = _fold(s);
    final first = f.isNotEmpty && RegExp('[a-z]').hasMatch(f[0]) ? f[0].toUpperCase() : '#';
    if (!jumps.any((j) => j.$1 == first)) jumps.add((first, i));
  }
  return jumps;
}

/// En qué canción cae [x] (0..1) de una regla repartida por duración.
int indexAtFraction(List<int> seconds, double x) {
  if (seconds.isEmpty) return 0;
  final total = seconds.fold<int>(0, (a, b) => a + math.max(1, b));
  var left = x.clamp(0.0, 1.0) * total;
  for (final (i, s) in seconds.indexed) {
    left -= math.max(1, s);
    if (left < 0) return i;
  }
  return seconds.length - 1;
}
