import 'download_source.dart';

/// Por encima de esta diferencia de duración el candidato se descarta sin más.
const maxMatchDurationDiffSeconds = 30;

/// Diferencia de duración con la que se da el bonus máximo.
const exactDurationDiffSeconds = 2;

const _durationMaxScore = 50.0;
const _titleMaxScore = 40.0;
const _filteredWordPenalty = 70.0;

/// Puntaje mínimo para sustituir/descargar sin pedir confirmación.
const acceptableScoreThreshold = 55.0;

/// Puntaje mínimo para ofrecerlo como "dudosa" (el usuario decide).
const doubtfulScoreThreshold = 30.0;

/// Palabras que delatan una versión distinta de la grabación original. Ya
/// normalizadas (minúsculas, sin acentos).
const filteredMatchWords = <String>[
  'live',
  'en vivo',
  'cover',
  'lyrics',
  'lyric video',
  'letra',
  'karaoke',
  'sing along',
  'singalong',
  'backing track',
  'minus one',
  'instrumental',
  'reaction',
  'remix',
  'sped up',
  'slowed',
  '8d',
  'nightcore',
  'concert',
  'concierto',
];

enum MatchLevel { acceptable, doubtful, rejected }

class ScoredCandidate {
  final RemoteTrack track;
  final double score;
  final int durationDiffSeconds;
  final double durationScore;

  /// Fracción (0..1) de las palabras del título de referencia presentes en el candidato.
  final double titleCoverage;
  final double filteredPenalty;
  final MatchLevel level;

  const ScoredCandidate({
    required this.track,
    required this.score,
    required this.durationDiffSeconds,
    required this.durationScore,
    required this.titleCoverage,
    required this.filteredPenalty,
    required this.level,
  });
}

const _accents = {
  'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a', 'å': 'a',
  'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
  'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
  'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o',
  'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
  'ñ': 'n', 'ç': 'c',
};

String _lowerNoAccents(String s) {
  final lower = s.toLowerCase();
  final b = StringBuffer();
  for (final r in lower.runes) {
    final ch = String.fromCharCode(r);
    b.write(_accents[ch] ?? ch);
  }
  return b.toString();
}

String _collapse(String s) => s.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

/// Minúsculas, sin acentos, sin paréntesis/corchetes (ruido tipo "(Official
/// Video)"), sin "feat/ft", sin símbolos y con los espacios colapsados.
String normalizeForMatch(String input) {
  var s = _lowerNoAccents(input);
  s = s.replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ');
  s = s.replaceAll(RegExp(r'\b(feat|ft|featuring)\b\.?'), ' ');
  return _collapse(s);
}

/// Como [normalizeForMatch] pero conservando el texto entre paréntesis, que es
/// justo donde suele estar "(Live)" o "[Lyrics]".
String _normalizeKeepingBrackets(String input) => _collapse(_lowerNoAccents(input));

/// Normalización que conserva el texto entre paréntesis: distingue "Canción" de
/// "Canción (Live)", cosa que [normalizeForMatch] no hace a propósito.
String normalizeKeepingBrackets(String input) => _normalizeKeepingBrackets(input);

/// Palabras filtradas que contiene [title] (puede haber varias).
List<String> filteredWordsIn(String title) {
  final padded = ' ${_normalizeKeepingBrackets(title)} ';
  return [
    for (final w in filteredMatchWords)
      if (padded.contains(' $w ')) w,
  ];
}

double _titleCoverage(String referenceTitle, String candidateTitle) {
  final ref = normalizeForMatch(referenceTitle).split(' ').where((t) => t.isNotEmpty).toSet();
  if (ref.isEmpty) return 0.5;
  final cand = normalizeForMatch(candidateTitle).split(' ').where((t) => t.isNotEmpty).toSet();
  return ref.where(cand.contains).length / ref.length;
}

/// Puntúa [candidate] frente a la pista de referencia. La duración pesa más
/// que el título; una palabra filtrada que la referencia no tiene hunde el
/// puntaje. Más de [maxMatchDurationDiffSeconds] de diferencia = rechazada.
ScoredCandidate scoreCandidate(
  RemoteTrack candidate, {
  required String referenceTitle,
  required int targetDurationSeconds,
}) {
  final diff = (candidate.durationSeconds - targetDurationSeconds).abs();
  final durationScore = diff <= exactDurationDiffSeconds
      ? _durationMaxScore
      : (_durationMaxScore - (diff - exactDurationDiffSeconds) * 1.5).clamp(0.0, _durationMaxScore).toDouble();
  final coverage = _titleCoverage(referenceTitle, candidate.title);

  final referenceFiltered = filteredWordsIn(referenceTitle).toSet();
  // El nombre del canal cuenta: muchos karaokes dicen "karaoke" solo en el canal, no en el título.
  final unwanted = filteredWordsIn('${candidate.title} ${candidate.artist}').where((w) => !referenceFiltered.contains(w));
  final penalty = unwanted.isEmpty ? 0.0 : _filteredWordPenalty;

  final score = durationScore + coverage * _titleMaxScore - penalty;
  final level = diff > maxMatchDurationDiffSeconds
      ? MatchLevel.rejected
      : score >= acceptableScoreThreshold
          ? MatchLevel.acceptable
          : score >= doubtfulScoreThreshold
              ? MatchLevel.doubtful
              : MatchLevel.rejected;
  return ScoredCandidate(
    track: candidate,
    score: score,
    durationDiffSeconds: diff,
    durationScore: durationScore,
    titleCoverage: coverage,
    filteredPenalty: penalty,
    level: level,
  );
}

/// Candidatos puntuados, el mejor primero. Ignora los sin duración conocida y
/// el que tenga [excludeId].
List<ScoredCandidate> rankCandidates(
  List<RemoteTrack> candidates, {
  required String referenceTitle,
  required int targetDurationSeconds,
  String? excludeId,
  bool Function(RemoteTrack)? exclude,
}) {
  final seen = <String>{};
  final scored = <ScoredCandidate>[];
  for (final c in candidates) {
    if (c.durationSeconds <= 0 || c.id == excludeId || (exclude?.call(c) ?? false) || !seen.add(c.id)) continue;
    scored.add(scoreCandidate(c, referenceTitle: referenceTitle, targetDurationSeconds: targetDurationSeconds));
  }
  // sort de Dart no es estable: el índice conserva el orden del buscador en empates.
  final order = {for (var i = 0; i < scored.length; i++) scored[i]: i};
  scored.sort((a, b) {
    final c = b.score.compareTo(a.score);
    return c != 0 ? c : order[a]!.compareTo(order[b]!);
  });
  return scored;
}

/// El mejor candidato (aunque sea rechazado: mirar su [ScoredCandidate.level]), o `null` si no hay ninguno comparable.
ScoredCandidate? pickBestCandidate(
  List<RemoteTrack> candidates, {
  required String referenceTitle,
  required int targetDurationSeconds,
  String? excludeId,
}) {
  final ranked = rankCandidates(
    candidates,
    referenceTitle: referenceTitle,
    targetDurationSeconds: targetDurationSeconds,
    excludeId: excludeId,
  );
  return ranked.isEmpty ? null : ranked.first;
}

/// Búsqueda en dos pasadas con puntuación: YouTube Music (canciones) primero;
/// si el mejor no llega a "aceptable", se suman los vídeos normales de
/// "[query] audio". Los errores de búsqueda se propagan.
Future<List<ScoredCandidate>> searchAndRank(
  DownloadSource source,
  String query, {
  required String referenceTitle,
  required int targetDurationSeconds,
  String? excludeId,
  bool Function(RemoteTrack)? exclude,
  int limit = 12,
}) async {
  List<ScoredCandidate> rank(List<RemoteTrack> c) => rankCandidates(
        c,
        referenceTitle: referenceTitle,
        targetDurationSeconds: targetDurationSeconds,
        excludeId: excludeId,
        exclude: exclude,
      );

  final musicResults = await source.search(query, limit: limit, music: true);
  var ranked = rank(musicResults);
  if (ranked.isEmpty || ranked.first.level != MatchLevel.acceptable) {
    final videoResults = await source.search('$query audio', limit: limit);
    ranked = rank([...musicResults, ...videoResults]);
  }
  return ranked;
}
