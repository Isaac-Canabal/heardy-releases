import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/song.dart';
import '../providers/download_provider.dart';
import '../services/download_source.dart';
import '../services/match_scoring.dart';
import '../services/rematch_service.dart';
import '../theme/app_theme.dart';
import 'match_alternatives_sheet.dart';

/// Una canción que el usuario confirmó cambiar y el vídeo que la sustituye.
class RematchReplacement {
  final RematchSong song;
  final RemoteTrack track;
  const RematchReplacement(this.song, this.track);
}

/// Estado de una fila de la revisión: qué candidato se propone y si se aplica.
class RematchReviewEntry {
  final RematchResult result;
  ScoredCandidate? chosen;
  bool included;

  RematchReviewEntry(this.result)
      : chosen = result.proposal,
        included = result.proposal?.level == MatchLevel.acceptable;

  List<ScoredCandidate> get options => [
        if (result.proposal != null) result.proposal!,
        ...result.alternatives,
      ];
}

/// Lo confirmado: sólo filas marcadas que tienen candidato elegido.
List<RematchReplacement> buildReplacements(List<RematchReviewEntry> entries) => [
      for (final e in entries)
        if (e.included && e.chosen != null) RematchReplacement(e.result.song, e.chosen!.track),
    ];

class RematchQueueOutcome {
  final int queued;
  final int skipped;
  const RematchQueueOutcome(this.queued, this.skipped);
}

/// Encola las sustituciones en [playlistId]. Una pista nueva que ya está en la
/// playlist (misma URL) se omite: no hay nada que descargar ni que reemplazar.
Future<RematchQueueOutcome> queueRematchReplacements(
  DownloadProvider provider,
  String playlistId,
  List<RematchReplacement> replacements,
  List<Song> playlistSongs,
) async {
  final present = {for (final s in playlistSongs) if (s.sourceUrl != null) s.sourceUrl!};
  var queued = 0;
  var skipped = 0;
  for (final r in replacements) {
    if (present.contains(r.track.sourceUrl)) {
      skipped++;
      continue;
    }
    final ok = await provider.enqueueReplacement(r.track, playlistId: playlistId, replacesSongId: r.song.id);
    if (ok) {
      queued++;
    } else {
      skipped++;
    }
  }
  return RematchQueueOutcome(queued, skipped);
}

String _mmss(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// Revisión de propuestas. Devuelve lo confirmado, o `null` si se canceló.
Future<List<RematchReplacement>?> showRematchReviewSheet(BuildContext context, List<RematchResult> results) {
  return showModalBottomSheet<List<RematchReplacement>>(
    context: context,
    backgroundColor: AppTheme.surface,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => RematchReviewSheet(results: results),
  );
}

class RematchReviewSheet extends StatefulWidget {
  final List<RematchResult> results;
  const RematchReviewSheet({super.key, required this.results});

  @override
  State<RematchReviewSheet> createState() => _RematchReviewSheetState();
}

class _RematchReviewSheetState extends State<RematchReviewSheet> {
  late final List<RematchReviewEntry> _entries = [for (final r in widget.results) RematchReviewEntry(r)];

  Future<void> _change(RematchReviewEntry e) async {
    final l10n = AppLocalizations.of(context)!;
    final chosen = e.chosen;
    final result = await showMatchAlternativesSheet(
      context,
      title: e.result.song.title,
      subtitle: l10n.rematchSearchedWith(e.result.searchedTitle),
      current: chosen,
      alternatives: [for (final o in e.options) if (o.track.id != chosen?.track.id) o],
      discardLabel: l10n.rematchKeepCurrent,
    );
    if (result == null || !mounted) return;
    setState(() {
      if (result.discard) {
        e.chosen = null;
        e.included = false;
      } else {
        e.chosen = result.pick;
        e.included = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final replacements = buildReplacements(_entries);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(l10n.rematchReviewTitle, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
              ),
              TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _entries.length,
            separatorBuilder: (_, __) => Divider(color: Colors.white.withValues(alpha: 0.08), height: 16),
            itemBuilder: (_, i) => _RematchRow(
              key: Key('rematch_row_$i'),
              entry: _entries[i],
              onToggle: (v) => setState(() => _entries[i].included = v),
              onChange: () => _change(_entries[i]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('rematch_apply'),
              onPressed: replacements.isEmpty ? null : () => Navigator.pop(context, replacements),
              child: Text(replacements.isEmpty ? l10n.rematchNothingToApply : l10n.rematchApply(replacements.length)),
            ),
          ),
        ),
      ],
    );
  }
}

class _RematchRow extends StatelessWidget {
  final RematchReviewEntry entry;
  final ValueChanged<bool> onToggle;
  final VoidCallback onChange;
  const _RematchRow({super.key, required this.entry, required this.onToggle, required this.onChange});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final song = entry.result.song;
    final chosen = entry.chosen;
    final dim = TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12);
    final doubtful = chosen != null && chosen.level != MatchLevel.acceptable;
    final color = doubtful ? Colors.orangeAccent : Colors.greenAccent;
    final hasOptions = entry.options.isNotEmpty;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: entry.included && chosen != null,
          onChanged: chosen == null ? null : (v) => onToggle(v ?? false),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.rematchCurrentLabel('${song.artist} - ${song.title} · ${_mmss(song.durationSeconds)}'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              if (chosen != null)
                Text(
                  '→ ${chosen.track.artist} - ${chosen.track.title} · ${_mmss(chosen.track.durationSeconds)} · '
                  '${doubtful ? l10n.matchLevelDoubtful : l10n.matchLevelGood}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontSize: 12),
                )
              else
                Text(entry.result.failed ? l10n.rematchFailedRow : l10n.rematchNoChange, style: dim),
              Text(l10n.rematchSearchedWith(entry.result.searchedTitle), maxLines: 1, overflow: TextOverflow.ellipsis, style: dim),
              if (entry.result.needsManualReview)
                Text(l10n.rematchManualReview, style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
            ],
          ),
        ),
        if (hasOptions)
          TextButton(key: const Key('rematch_change'), onPressed: onChange, child: Text(l10n.rematchChange)),
      ],
    );
  }
}

/// Lista con casillas del modo selección de "Rebuscar".
class RematchSelectionList extends StatelessWidget {
  final List<Song> songs;
  final Set<String> selected;
  final void Function(String songId) onToggle;
  final EdgeInsetsGeometry padding;

  const RematchSelectionList({
    super.key,
    required this.songs,
    required this.selected,
    required this.onToggle,
    this.padding = const EdgeInsets.only(top: 8, bottom: 90),
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: padding,
      itemCount: songs.length,
      itemBuilder: (_, i) {
        final song = songs[i];
        return CheckboxListTile(
          key: Key('rematch_tile_${song.id}'),
          value: selected.contains(song.id),
          onChanged: (_) => onToggle(song.id),
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
          subtitle: Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: 0.55))),
        );
      },
    );
  }
}

/// Barra inferior del modo selección: "Seleccionar todas", "Rebuscar (N)" y "Cancelar".
class RematchSelectionBar extends StatelessWidget {
  final int selectedCount;
  final int totalCount;
  final VoidCallback onToggleAll;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const RematchSelectionBar({
    super.key,
    required this.selectedCount,
    required this.totalCount,
    required this.onToggleAll,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final allSelected = totalCount > 0 && selectedCount == totalCount;
    return Material(
      color: AppTheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              TextButton(
                key: const Key('rematch_select_all'),
                onPressed: onToggleAll,
                child: Text(allSelected ? l10n.rematchSelectNone : l10n.rematchSelectAll),
              ),
              const Spacer(),
              TextButton(key: const Key('rematch_cancel'), onPressed: onCancel, child: Text(l10n.commonCancel)),
              const SizedBox(width: 8),
              FilledButton(
                key: const Key('rematch_confirm'),
                onPressed: selectedCount == 0 ? null : onConfirm,
                child: Text(l10n.rematchAction(selectedCount)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
