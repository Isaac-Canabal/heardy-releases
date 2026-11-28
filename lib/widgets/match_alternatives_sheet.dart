import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/match_scoring.dart';
import '../services/spotify_match.dart';
import '../theme/app_theme.dart';

/// Lo que el usuario decidió en la hoja: otro candidato (o el actual, para
/// confirmarlo) o descartar la pista. `null` en la hoja = cerró sin decidir.
class MatchSheetResult {
  final ScoredCandidate? pick;
  final bool discard;
  const MatchSheetResult.pick(ScoredCandidate this.pick) : discard = false;
  const MatchSheetResult.discard()
      : pick = null,
        discard = true;
}

/// Hoja reutilizable para elegir entre el candidato [current] y sus
/// [alternatives] (Importar Spotify y Rebuscar).
Future<MatchSheetResult?> showMatchAlternativesSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  ScoredCandidate? current,
  required List<ScoredCandidate> alternatives,
  bool allowDiscard = true,
  String? discardLabel,
}) {
  return showModalBottomSheet<MatchSheetResult>(
    context: context,
    backgroundColor: AppTheme.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => MatchAlternativesSheet(
      title: title,
      subtitle: subtitle,
      current: current,
      alternatives: alternatives,
      allowDiscard: allowDiscard,
      discardLabel: discardLabel,
    ),
  );
}

class MatchAlternativesSheet extends StatelessWidget {
  final String title;
  final String? subtitle;
  final ScoredCandidate? current;
  final List<ScoredCandidate> alternatives;
  final bool allowDiscard;
  final String? discardLabel;

  const MatchAlternativesSheet({
    super.key,
    required this.title,
    this.subtitle,
    this.current,
    required this.alternatives,
    this.allowDiscard = true,
    this.discardLabel,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          children: [
            Text(l10n.matchSheetTitle, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
            ),
            if (subtitle != null)
              Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 12)),
            const SizedBox(height: 12),
            if (current != null) ...[
              _SectionLabel(l10n.matchSheetCurrent),
              _CandidateTile(candidate: current!, keyName: 'match_current', isCurrent: true),
            ],
            _SectionLabel(l10n.matchSheetAlternatives),
            if (alternatives.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(l10n.matchSheetNoAlternatives, style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13)),
              ),
            for (var i = 0; i < alternatives.length; i++)
              _CandidateTile(candidate: alternatives[i], keyName: 'match_alternative_$i'),
            if (allowDiscard) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                key: const Key('match_discard'),
                onPressed: () => Navigator.pop(context, const MatchSheetResult.discard()),
                icon: const Icon(Icons.block_rounded, color: Colors.redAccent, size: 18),
                label: Text(discardLabel ?? l10n.matchSheetDiscard, style: const TextStyle(color: Colors.redAccent)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 2),
        child: Text(text, style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 11, fontWeight: FontWeight.w700)),
      );
}

class _CandidateTile extends StatelessWidget {
  final ScoredCandidate candidate;
  final String keyName;
  final bool isCurrent;
  const _CandidateTile({required this.candidate, required this.keyName, this.isCurrent = false});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final doubtful = candidate.level != MatchLevel.acceptable;
    final color = doubtful ? Colors.orangeAccent : Colors.greenAccent;
    return ListTile(
      key: Key(keyName),
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(doubtful ? Icons.help_outline_rounded : Icons.check_circle_rounded, color: color, size: 20),
      title: Text(candidate.track.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14)),
      subtitle: Text(
        l10n.matchCandidateInfo(
          candidate.track.artist,
          doubtful ? l10n.matchLevelDoubtful : l10n.matchLevelGood,
          candidate.durationDiffSeconds,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: color.withValues(alpha: 0.85), fontSize: 12),
      ),
      trailing: TextButton(
        onPressed: () => Navigator.pop(context, MatchSheetResult.pick(candidate)),
        child: Text(l10n.matchSheetUse),
      ),
    );
  }
}

/// Estado visible de una fila de la revisión de Spotify.
enum SpotifyRowStatus { good, review, doubtful, discarded, none }

SpotifyRowStatus spotifyRowStatus(SpotifyMatch m) {
  if (m.isGoodMatch) return SpotifyRowStatus.good;
  if (m.isAcceptable) return SpotifyRowStatus.review;
  if (m.isDoubtful) return SpotifyRowStatus.doubtful;
  if (m.youtubeTrack == null && m.alternatives.isNotEmpty) return SpotifyRowStatus.discarded;
  return SpotifyRowStatus.none;
}

/// Hay algo que el usuario pueda cambiar: un candidato actual o alternativas.
bool spotifyMatchIsReviewable(SpotifyMatch m) => m.youtubeTrack != null || m.alternatives.isNotEmpty;

/// El candidato actual de [m] como [ScoredCandidate] (sólo para mostrarlo).
ScoredCandidate? currentCandidateOf(SpotifyMatch m) {
  final t = m.youtubeTrack;
  if (t == null) return null;
  return ScoredCandidate(
    track: t,
    score: m.score ?? 0,
    durationDiffSeconds: m.durationDiffSeconds ?? 0,
    durationScore: 0,
    titleCoverage: 0,
    filteredPenalty: 0,
    level: m.level ?? MatchLevel.acceptable,
  );
}

/// Aplica la decisión del usuario sobre [m]. Elegir (o confirmar) un candidato
/// lo vuelve aceptable porque lo decidió una persona; descartar deja la pista
/// sin candidato pero conserva las opciones para volver a elegir.
SpotifyMatch applyMatchSheetResult(SpotifyMatch m, MatchSheetResult result) {
  final current = currentCandidateOf(m);
  if (result.discard) {
    return SpotifyMatch(
      original: m.original,
      alternatives: [if (current != null) current, ...m.alternatives],
    );
  }
  final chosen = result.pick!;
  final rest = [
    if (current != null && current.track.id != chosen.track.id) current,
    ...m.alternatives.where((a) => a.track.id != chosen.track.id),
  ];
  return SpotifyMatch(
    original: m.original,
    youtubeTrack: chosen.track,
    durationDiffSeconds: chosen.durationDiffSeconds,
    score: chosen.score,
    level: MatchLevel.acceptable,
    alternatives: rest,
  );
}
