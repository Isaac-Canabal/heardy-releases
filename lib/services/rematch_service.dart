import 'download_source.dart';
import 'match_scoring.dart';

/// Palabras que sólo son envoltorio del vídeo (no delatan otra versión pero
/// tampoco son parte del título).
const _wrapperWords = <String>[
  'official',
  'oficial',
  'video',
  'audio',
  'visualizer',
  'visualiser',
  'hd',
  'hq',
  '4k',
  'remaster',
  'remastered',
  'remasterizado',
  'music video',
  'videoclip',
  'clip',
  'topic',
  'mv',
  'explicit',
];

/// Lo que puede abrir un tramo descartable: palabras filtradas + envoltorio.
final _leadTerms = <List<String>>[
  for (final t in [...filteredMatchWords, ..._wrapperWords]) t.split(' '),
]..sort((a, b) => b.length.compareTo(a.length));

const _connectors = {'at', 'in', 'from', 'on', 'by', 'de', 'del', 'en', 'desde', 'with', 'con'};
const _fillers = {'version', 'versión', 'session', 'performance', 'the', 'el', 'la', 'of', 'a'};

class CleanedTitle {
  final String text;

  /// True si no quedó nada útil tras limpiar y se conservó el original.
  final bool needsManualReview;

  const CleanedTitle(this.text, {this.needsManualReview = false});
}

List<String> _tokens(String s) {
  final n = normalizeKeepingBrackets(s);
  return n.isEmpty ? const [] : n.split(' ');
}

int _leadTermLength(List<String> tokens, int start) {
  for (final term in _leadTerms) {
    if (start + term.length > tokens.length) continue;
    var ok = true;
    for (var i = 0; i < term.length; i++) {
      if (tokens[start + i] != term[i]) {
        ok = false;
        break;
      }
    }
    if (ok) return term.length;
  }
  return 0;
}

bool _isNoiseToken(List<String> tokens, int i) =>
    _fillers.contains(tokens[i]) || RegExp(r'^\d+$').hasMatch(tokens[i]) || _leadTermLength(tokens, i) > 0;

/// Un tramo tras un guion es envoltorio si abre con una palabra filtrada o de
/// envoltorio y lo que sigue es nada, relleno ("version", años), otro
/// envoltorio, o una preposición (lugar o intérprete: "Live at Wembley").
/// "Live Forever" o "Cover Me" no cumplen: lo que sigue ya es título.
bool _isWrapperSegment(String segment) {
  final t = _tokens(segment);
  if (t.isEmpty) return false;
  final lead = _leadTermLength(t, 0);
  if (lead == 0) return false;
  if (lead == t.length) return true;
  if (_connectors.contains(t[lead])) return true;
  for (var i = lead; i < t.length; i++) {
    if (!_isNoiseToken(t, i)) return false;
  }
  return true;
}

/// Un paréntesis/corchete se descarta si contiene alguna palabra filtrada o de
/// envoltorio, o "feat/ft".
bool _isWrapperBracket(String inner) {
  final t = _tokens(inner);
  if (t.isEmpty) return true;
  if (t.first == 'feat' || t.first == 'ft' || t.first == 'featuring') return true;
  for (var i = 0; i < t.length; i++) {
    if (_leadTermLength(t, i) > 0) return true;
  }
  return false;
}

/// Quita del título los envoltorios y las palabras de otra versión ("Live",
/// "Cover", "Lyrics"…) SÓLO si van entre paréntesis/corchetes o tras un guion,
/// así "Live Forever" o "Cover Me" quedan intactos. Quita también "feat./ft."
/// sobrante y un "[artist] - " pegado delante. Si no queda nada útil, devuelve
/// el original con [CleanedTitle.needsManualReview].
CleanedTitle cleanTitleForRematch(String title, {String artist = ''}) {
  var s = title.trim();

  s = s.replaceAllMapped(RegExp(r'\(([^)]*)\)|\[([^\]]*)\]'), (m) {
    final inner = m.group(1) ?? m.group(2) ?? '';
    return _isWrapperBracket(inner) ? ' ' : m.group(0)!;
  });

  final parts = s.split(RegExp(r'\s+[-–—|]\s+'));
  var segments = parts.map((p) => p.trim()).where((p) => p.isNotEmpty).toList();

  final normArtist = normalizeKeepingBrackets(artist);
  if (normArtist.isNotEmpty && segments.length > 1 && normalizeKeepingBrackets(segments.first) == normArtist) {
    segments = segments.sublist(1);
  }
  if (segments.length > 1) {
    final kept = [segments.first, ...segments.skip(1).where((seg) => !_isWrapperSegment(seg))];
    segments = kept;
  }
  s = segments.join(' - ');

  s = s.replaceAll(RegExp(r'\s+(feat|ft|featuring)\b\.?\s.*$', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'[\s\-–—|,:;]+$'), '').trim();

  final useful = normalizeForMatch(s).replaceAll(' ', '');
  if (useful.length < 2) return CleanedTitle(title.trim(), needsManualReview: true);
  return CleanedTitle(s);
}

/// Lo que Rebuscar necesita saber de una canción de la biblioteca.
class RematchSong {
  final String id;
  final String title;
  final String artist;
  final int durationSeconds;
  final String? sourceUrl;
  final String? sourceId;

  const RematchSong({
    required this.id,
    required this.title,
    required this.artist,
    required this.durationSeconds,
    this.sourceUrl,
    this.sourceId,
  });
}

class RematchResult {
  final RematchSong song;

  /// Título limpio con el que se buscó.
  final String searchedTitle;
  final bool needsManualReview;

  /// Mejor candidato aceptable o dudoso; `null` = sin cambios.
  final ScoredCandidate? proposal;
  final List<ScoredCandidate> alternatives;

  /// La búsqueda falló (cuenta como "sin cambios").
  final bool failed;

  const RematchResult({
    required this.song,
    required this.searchedTitle,
    this.needsManualReview = false,
    this.proposal,
    this.alternatives = const [],
    this.failed = false,
  });

  bool get hasProposal => proposal != null;
}

/// True si [candidate] es el mismo vídeo que [song] ya tiene, o un título
/// idéntico (con sus paréntesis) al actual.
bool isCurrentVersion(RemoteTrack candidate, RematchSong song) {
  if (song.sourceId != null && song.sourceId!.isNotEmpty && candidate.id == song.sourceId) return true;
  final url = song.sourceUrl;
  if (url != null && url.isNotEmpty) {
    if (candidate.sourceUrl == url) return true;
    if (candidate.id.isNotEmpty && url.contains(candidate.id)) return true;
  }
  final current = normalizeKeepingBrackets(song.title);
  return current.isNotEmpty && normalizeKeepingBrackets(candidate.title) == current;
}

/// Consulta y título de referencia para Rebuscar. Las canciones descargadas
/// guardan el nombre del canal como artista ("Pizza Music"), y buscarlo sesga
/// los resultados hacia ese canal; si el título ya trae "Artista - Título" se
/// usa ese artista y se ignora el campo.
({String query, String referenceTitle}) rematchQueryFor(String cleanedTitle, String artist) {
  final parts = cleanedTitle.split(RegExp(r'\s+[-–—|]\s+')).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
  if (parts.length > 1) {
    final title = parts.skip(1).join(' ');
    return (query: '${parts.first} $title', referenceTitle: title);
  }
  return (query: '$artist $cleanedTitle'.trim(), referenceTitle: cleanedTitle);
}

/// Busca de nuevo [song] con el título limpio, sin el vídeo actual.
Future<RematchResult> rematchSong(RematchSong song, DownloadSource source, {int searchLimit = 12}) async {
  final cleaned = cleanTitleForRematch(song.title, artist: song.artist);
  final q = rematchQueryFor(cleaned.text, song.artist);
  final ranked = await searchAndRank(
    source,
    q.query,
    referenceTitle: q.referenceTitle,
    targetDurationSeconds: song.durationSeconds,
    exclude: (c) => isCurrentVersion(c, song),
    limit: searchLimit,
  );
  final usable = [
    for (final c in ranked)
      if (c.level != MatchLevel.rejected) c,
  ];
  return RematchResult(
    song: song,
    searchedTitle: cleaned.text,
    needsManualReview: cleaned.needsManualReview,
    proposal: usable.isEmpty ? null : usable.first,
    alternatives: usable.skip(1).take(4).toList(),
  );
}

/// Rebusca [songs] con [concurrency] búsquedas a la vez y conserva el orden.
/// Una búsqueda fallida queda "sin cambios"; tras [maxConsecutiveFailures]
/// seguidas se relanza el error. Si [isCancelled] se activa, se devuelven
/// sólo las ya terminadas.
Future<List<RematchResult>> rematchSongs(
  List<RematchSong> songs,
  DownloadSource source, {
  int concurrency = 3,
  int maxConsecutiveFailures = 5,
  bool Function()? isCancelled,
  void Function(int done, int total)? onProgress,
}) async {
  final results = List<RematchResult?>.filled(songs.length, null);
  var next = 0;
  var done = 0;
  var consecutiveFailures = 0;
  Object? fatal;

  Future<void> worker() async {
    while (fatal == null && !(isCancelled?.call() ?? false) && next < songs.length) {
      final i = next++;
      try {
        results[i] = await rematchSong(songs[i], source);
        consecutiveFailures = 0;
      } on DownloadSourceException catch (e) {
        results[i] = RematchResult(
          song: songs[i],
          searchedTitle: cleanTitleForRematch(songs[i].title, artist: songs[i].artist).text,
          failed: true,
        );
        if (++consecutiveFailures >= maxConsecutiveFailures) fatal ??= e;
      }
      onProgress?.call(++done, songs.length);
    }
  }

  await Future.wait([for (var w = 0; w < concurrency; w++) worker()]);
  if (fatal != null) throw fatal!;
  return [
    for (final r in results)
      if (r != null) r,
  ];
}
