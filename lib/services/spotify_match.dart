import 'download_source.dart';
import 'match_scoring.dart';
import 'spotify_service.dart';

/// Diferencia de duración que se acepta como "misma canción, sin dudarlo".
const goodMatchToleranceSeconds = 3;

/// Por encima de esto, la coincidencia se descarta — regla rescatada del
/// `searchAndDownload` original (ver CLAUDE.md, Fase 8): más vale no
/// descargar nada que entregar la canción equivocada (versión en vivo,
/// cover, remix…) sin que el usuario se entere.
const maxMatchToleranceSeconds = 30;

/// El resultado de intentar emparejar una pista de Spotify con un vídeo de
/// YouTube. `youtubeTrack` es `null` si no hubo ningún candidato comparable.
///
/// [score]/[level]/[alternatives] vienen de `match_scoring.dart`; si faltan
/// (instancias construidas a mano) rige sólo la tolerancia de duración.
class SpotifyMatch {
  final SpotifyTrackInfo original;
  final RemoteTrack? youtubeTrack;
  final int? durationDiffSeconds;
  final double? score;
  final MatchLevel? level;

  /// Siguientes mejores candidatos no rechazados, para que el usuario elija otro.
  final List<ScoredCandidate> alternatives;

  const SpotifyMatch({
    required this.original,
    this.youtubeTrack,
    this.durationDiffSeconds,
    this.score,
    this.level,
    this.alternatives = const [],
  });

  /// True si hay coincidencia fiable — esto es lo único que decide si la pista
  /// entra en la descarga por lotes.
  bool get isAcceptable {
    if (youtubeTrack == null || durationDiffSeconds == null) return false;
    if (level != null) return level == MatchLevel.acceptable;
    return durationDiffSeconds! <= maxMatchToleranceSeconds;
  }

  /// Hay candidato pero no es seguro: requiere que el usuario lo confirme.
  bool get isDoubtful => youtubeTrack != null && level == MatchLevel.doubtful;

  /// Coincidencia "limpia", sin necesidad de revisar. `isAcceptable` ya lo
  /// implica; existe aparte sólo para matizar la UI (aceptable-pero-revisa
  /// vs. buena sin más).
  bool get isGoodMatch => isAcceptable && durationDiffSeconds! <= goodMatchToleranceSeconds;
}

/// Elige, entre [candidates], el que tenga la duración más cercana a
/// [targetDurationSeconds]. Nunca compara por título/artista — son mucho
/// menos fiables entre plataformas (traducciones, "(Official Video)",
/// mayúsculas distintas...) que la duración exacta en segundos.
///
/// Ignora candidatos sin duración conocida (no hay nada que comparar);
/// devuelve `null` si ninguno lo es.
RemoteTrack? pickClosestByDuration(List<RemoteTrack> candidates, int targetDurationSeconds) {
  RemoteTrack? best;
  int? bestDiff;
  for (final candidate in candidates) {
    if (candidate.durationSeconds <= 0) continue;
    final diff = (candidate.durationSeconds - targetDurationSeconds).abs();
    if (bestDiff == null || diff < bestDiff) {
      best = candidate;
      bestDiff = diff;
    }
  }
  return best;
}

/// Busca en YouTube el equivalente de [track] y evalúa la coincidencia.
/// No lanza por "no encontré nada" — un [SpotifyMatch] con `youtubeTrack:
/// null` es un resultado válido y esperado, no un error de red.
///
/// Dos pasadas: primero YouTube Music (canciones), y sólo si el mejor no llega
/// a "aceptable", vídeos normales con "audio" en la consulta; se puntúa todo
/// junto. Un error de búsqueda en cualquiera de las dos se propaga.
Future<SpotifyMatch> matchSpotifyTrack(
  SpotifyTrackInfo track,
  DownloadSource source, {
  int searchLimit = 12,
}) async {
  final query = '${track.artist} ${track.title}';
  final ranked = await searchAndRank(
    source,
    query,
    referenceTitle: track.title,
    targetDurationSeconds: track.durationSeconds,
    limit: searchLimit,
  );
  if (ranked.isEmpty) {
    return SpotifyMatch(original: track, youtubeTrack: null, durationDiffSeconds: null);
  }
  final best = ranked.first;
  return SpotifyMatch(
    original: track,
    youtubeTrack: best.track,
    durationDiffSeconds: best.durationDiffSeconds,
    score: best.score,
    level: best.level,
    alternatives: [
      for (final c in ranked.skip(1))
        if (c.level != MatchLevel.rejected) c,
    ].take(4).toList(),
  );
}

/// Empareja [tracks] con [concurrency] búsquedas a la vez y conserva el orden.
///
/// Una búsqueda que falla cuenta como "sin coincidencia" para no perder una
/// lista de cientos de pistas por un fallo suelto; si fallan
/// [maxConsecutiveFailures] seguidas (sin red, bloqueo de YouTube) se relanza
/// el error, porque seguir sólo produciría una lista vacía.
Future<List<SpotifyMatch>> matchSpotifyTracks(
  List<SpotifyTrackInfo> tracks,
  DownloadSource source, {
  int concurrency = 3,
  int maxConsecutiveFailures = 5,
  void Function(int done, int total)? onProgress,
}) async {
  final results = List<SpotifyMatch?>.filled(tracks.length, null);
  var next = 0;
  var done = 0;
  var consecutiveFailures = 0;
  Object? fatal;

  Future<void> worker() async {
    while (fatal == null && next < tracks.length) {
      final i = next++;
      try {
        results[i] = await matchSpotifyTrack(tracks[i], source);
        consecutiveFailures = 0;
      } on DownloadSourceException catch (e) {
        results[i] = SpotifyMatch(original: tracks[i], youtubeTrack: null, durationDiffSeconds: null);
        if (++consecutiveFailures >= maxConsecutiveFailures) fatal ??= e;
      }
      onProgress?.call(++done, tracks.length);
    }
  }

  await Future.wait([for (var w = 0; w < concurrency; w++) worker()]);
  if (fatal != null) throw fatal!;
  return [for (final r in results) r!];
}
