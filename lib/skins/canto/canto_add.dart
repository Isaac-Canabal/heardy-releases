import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/download_provider.dart';
import '../../providers/music_provider.dart';
import '../../screens/incoming_audio_flow.dart';
import '../../screens/logic/import_flow_mixin.dart';
import '../../services/download_source.dart';
import '../../services/friendly_error.dart';
import '../../services/spotify_match.dart';
import '../../services/spotify_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/download_progress_card.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/match_alternatives_sheet.dart';
import '../skin_page.dart';
import 'canto_gaps.dart';
import 'canto_lettering.dart';
import 'canto_logic.dart';
import 'canto_options.dart';
import 'canto_spine.dart';
import 'canto_strings.dart';
import 'canto_widgets.dart';

/// Traer: un enlace, tus archivos y los huecos que quedan en los estantes.
class CantoAdd extends StatefulWidget {
  final bool active;
  const CantoAdd({super.key, required this.active});

  @override
  State<CantoAdd> createState() => _CantoAddState();
}

class _CantoAddState extends State<CantoAdd> with ImportFlowMixin {
  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    final folder = context.select<MusicProvider, String?>((m) => m.libraryRootUri);
    final shell = SkinShellScope.maybeOf(context);
    if (folder == null) {
      return SafeArea(
        child: CantoEmpty(
          title: l10n.importNoFolderTitle,
          body: l10n.importNoFolderBody,
          action: CantoButton(l10n.navInbox, onTap: () => shell?.selectPage(SkinPage.inbox)),
        ),
      );
    }
    final working = isAnalyzing || errorMessage != null || analyzedKind != null;
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              CantoHeader(CantoStrings.bring.of(context), size: 36),
              const SizedBox(height: 8),
              _pad(_field(look, l10n)),
              if (matchProgress != null && isAnalyzing) _pad(_matching(look, l10n)),
              if (errorMessage != null) _pad(_error(look, l10n)),
              if (analyzedKind == ImportUrlKind.video && analyzedTrack != null) _pad(_track(look, l10n, analyzedTrack!)),
              if (analyzedKind == ImportUrlKind.playlist && analyzedPlaylist != null) _pad(_playlist(look, l10n, analyzedPlaylist!)),
              if (analyzedKind == ImportUrlKind.spotify && analyzedSpotify != null && analyzedSpotifyMatches != null)
                _pad(_spotify(look, l10n, analyzedSpotify!, analyzedSpotifyMatches!)),
              const _Queue(),
              const _Waiting(),
              Offstage(
                offstage: working,
                child: CantoGaps(active: widget.active),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: kCantoGutter - 8),
                child: Wrap(children: [
                  CantoLink(CantoStrings.bringFiles.of(context), key: const Key('canto_bring_files'), onTap: () => pickAndImportAudio(context)),
                  if (shell != null && !shell.isDesktop) CantoLink(CantoStrings.explore.of(context), onTap: () => shell.selectPage(SkinPage.explore)),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pad(Widget child) => Padding(padding: const EdgeInsets.fromLTRB(kCantoGutter, 0, kCantoGutter, 18), child: child);

  Widget _field(CantoLook look, AppLocalizations l10n) => Row(
        children: [
          Expanded(
            child: GuideTarget(
              GuideTargetId.linkField,
              child: TextField(
                key: const Key('import_url_field'),
                controller: urlController,
                keyboardType: TextInputType.url,
                autocorrect: false,
                style: TextStyle(color: look.ink),
                onSubmitted: (_) => analyzeUrl(),
                decoration: InputDecoration(
                  hintText: l10n.importUrlHint,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
                  suffixIcon: IconButton(tooltip: l10n.importPasteTooltip, icon: Icon(Icons.content_paste_rounded, color: look.ink), onPressed: pasteFromClipboard),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GuideTarget(
            GuideTargetId.analyzeLink,
            child: Tooltip(
              message: CantoStrings.readLink.of(context),
              child: Material(
                key: const Key('analyze_button'),
                color: look.pop,
                child: InkWell(
                  onTap: isAnalyzing ? null : analyzeUrl,
                  child: SizedBox.square(
                    dimension: 56,
                    child: Center(
                      child: isAnalyzing
                          ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: look.onPop))
                          : Icon(Icons.arrow_forward_rounded, color: look.onPop, semanticLabel: CantoStrings.readLink.of(context)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );

  Widget _matching(CantoLook look, AppLocalizations l10n) {
    final p = matchProgress!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.importMatchingProgress(p.done, p.total), style: TextStyle(color: look.ink, fontSize: 13)),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: p.done / p.total, minHeight: 8, color: look.pop, backgroundColor: look.barSoft, borderRadius: BorderRadius.zero),
      ],
    );
  }

  Widget _error(CantoLook look, AppLocalizations l10n) => Container(
        decoration: BoxDecoration(color: look.paper, border: Border(left: BorderSide(color: AppColors.danger, width: 8))),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(errorMessage!, style: TextStyle(color: look.ink, fontSize: 14, height: 1.35)),
            if (errorIsOffline) ...[
              const SizedBox(height: 10),
              CantoButton(l10n.importSaveForLaterButton, key: const Key('save_for_later_button'), quiet: true, onTap: saveForLater),
            ],
          ],
        ),
      );

  Widget _found(CantoLook look, {required SpineItem item, required String title, required String subtitle, required List<Widget> below}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CantoCover.item(item, size: 104, look: look),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: CantoLettering.heading(look, 20)),
                    const SizedBox(height: 4),
                    Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink2, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...below,
        ],
      );

  Widget _track(CantoLook look, AppLocalizations l10n, RemoteTrack t) => _found(
        look,
        item: spineOfTrack(t),
        title: t.title,
        subtitle: '${t.artist}   ${cantoClock(t.durationSeconds)}',
        below: [
          GuideTarget(
            GuideTargetId.addLinkToPlaylist,
            child: CantoButton(l10n.importDownloadButton, key: const Key('download_track_button'), onTap: () => downloadTrack(t)),
          ),
        ],
      );

  /// Lo que viene se ve ya como un estante.
  Widget _shelf(CantoLook look, List<SpineItem> items) {
    final metrics = SpineMetrics(look, const {}, scale: .8);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: 112,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              itemBuilder: (context, i) => Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.only(right: 3),
                  child: CantoSpine(item: items[i], metrics: metrics, width: metrics.width(items[i]), height: 112, shelfId: 'traer'),
                ),
              ),
            ),
          ),
        ),
        Container(height: 6, color: look.calm ? look.line : look.wall.board),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _playlist(CantoLook look, AppLocalizations l10n, RemotePlaylist p) {
    final items = [for (final e in p.entries) spineOfTrack(e)];
    return _found(
      look,
      item: items.isEmpty ? SpineItem(id: 'p', title: p.name, artist: '', seconds: 0) : items.first,
      title: p.name,
      subtitle: l10n.importVideosCount(p.entries.length),
      below: [
        if (items.isNotEmpty) _shelf(look, items),
        GuideTarget(
          GuideTargetId.addLinkToPlaylist,
          child: CantoButton(l10n.importDownloadCountButton(p.entries.length),
              key: const Key('download_playlist_button'), onTap: p.entries.isEmpty ? null : () => downloadPlaylist(p)),
        ),
      ],
    );
  }

  Widget _spotify(CantoLook look, AppLocalizations l10n, SpotifyAnalysisResult s, List<SpotifyMatch> matches) {
    final good = matches.where((m) => m.isAcceptable).length;
    final doubtful = matches.where((m) => m.isDoubtful).length;
    return _found(
      look,
      item: SpineItem(id: 's', title: s.name, artist: '', seconds: 0, artUrl: s.thumbnailUrl),
      title: s.name,
      subtitle: ['Spotify', ?s.subtitle].join('   '),
      below: [
        if (s.isIncomplete)
          Padding(
            key: const Key('spotify_incomplete_notice'),
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(l10n.importSpotifyIncomplete(s.itemsRead ?? s.tracks.length, s.expectedTotal!), style: TextStyle(color: look.ink, fontSize: 13)),
          ),
        for (final (i, m) in matches.indexed) _match(look, l10n, i, m),
        const SizedBox(height: 8),
        Text(good == matches.length ? l10n.importSpotifyGoodMatchSummary(good, matches.length) : l10n.importSpotifyPartialMatchSummary(good, matches.length),
            style: TextStyle(color: look.ink2, fontSize: 13)),
        if (doubtful > 0) Text(l10n.importSpotifyDoubtfulHint(doubtful), key: const Key('spotify_doubtful_hint'), style: TextStyle(color: look.ink, fontSize: 13)),
        const SizedBox(height: 12),
        GuideTarget(
          GuideTargetId.addLinkToPlaylist,
          child: CantoButton(good == 0 ? l10n.importSpotifyNoMatchesButton : l10n.importDownloadCountButton(good),
              key: const Key('download_spotify_button'), onTap: good == 0 ? null : () => downloadSpotifyMatches(s, matches)),
        ),
      ],
    );
  }

  Widget _match(CantoLook look, AppLocalizations l10n, int i, SpotifyMatch m) {
    final d = m.durationDiffSeconds ?? 0;
    final (icon, color, label) = switch (spotifyRowStatus(m)) {
      SpotifyRowStatus.good => (Icons.check_circle_rounded, look.ink, l10n.importMatchGood(d)),
      SpotifyRowStatus.review => (Icons.error_outline_rounded, look.popText, l10n.importMatchReview(d)),
      SpotifyRowStatus.doubtful => (Icons.help_outline_rounded, look.popText, l10n.importMatchDoubtful(d)),
      SpotifyRowStatus.discarded => (Icons.block_rounded, look.ink2, l10n.importMatchDiscarded),
      SpotifyRowStatus.none => (Icons.block_rounded, look.ink2, l10n.importMatchNone),
    };
    return InkWell(
      key: Key('spotify_match_row_$i'),
      onTap: spotifyMatchIsReviewable(m) ? () => reviewSpotifyMatch(i) : null,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: look.line))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 18, color: color)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${m.original.title}, ${m.original.artist}',
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink, fontSize: 14, fontWeight: FontWeight.w600)),
                  Text(m.youtubeTrack?.title ?? l10n.importMatchNoResult, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink2, fontSize: 13)),
                  Text(label, style: TextStyle(color: color, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionRow extends StatelessWidget {
  final String title, action;
  final VoidCallback onTap;
  const _SectionRow(this.title, this.action, this.onTap);

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(title, style: CantoLettering.heading(CantoLook.of(context), 17))),
        CantoLink(action, onTap: onTap),
      ]);
}

class _Queue extends StatelessWidget {
  const _Queue();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<DownloadProvider>();
    final look = CantoLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    final current = p.current;
    final pending = [for (final j in p.queue) if (j.queueId != current?.queueId) j];
    if (current == null && pending.isEmpty && p.failures.isEmpty) return const SizedBox.shrink();
    final metrics = SpineMetrics(look, const {});
    return Padding(
      padding: const EdgeInsets.fromLTRB(kCantoGutter, 6, kCantoGutter, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (current != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DownloadProgressCard(
                title: current.displayTitle,
                subtitle: current.artist,
                phase: p.phase,
                progress: p.progress,
                queueRemaining: pending.length,
                onCancel: () => p.cancelJob(current.queueId),
                onCancelAll: p.cancelAll,
              ),
            )
          else if (pending.isNotEmpty)
            _SectionRow(l10n.importQueueSectionTitle, l10n.importCancelAllButton, p.cancelAll),
          for (final j in pending.take(40))
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: CantoLyingSpine(
                item: SpineItem(id: '${j.queueId}', title: j.displayTitle, artist: j.artist, seconds: 0),
                metrics: metrics,
                shelfId: 'cola',
                trailing: IconButton(tooltip: l10n.commonCancel, icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => p.cancelJob(j.queueId)),
              ),
            ),
          if (p.failures.isNotEmpty) ...[
            const SizedBox(height: 10),
            _SectionRow(l10n.importFailuresTitle, l10n.importDismissButton, p.clearFailures),
            for (final f in p.failures.take(40))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink, fontSize: 14, fontWeight: FontWeight.w700)),
                    Text(f.error != null ? localizedFriendlyError(l10n, f.error!).message : f.message, style: TextStyle(color: look.ink2, fontSize: 13)),
                    if (f.code != null) Text(l10n.errorCodeLine(f.code!), style: TextStyle(color: look.ink2, fontSize: 12)),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<DownloadProvider>();
    if (p.pendingImports.isEmpty) return const SizedBox.shrink();
    final look = CantoLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    final names = {for (final x in context.watch<MusicProvider>().playlists) x.id: x.name};
    return Padding(
      padding: const EdgeInsets.fromLTRB(kCantoGutter, 14, kCantoGutter, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionRow(l10n.importWaitlistTitle, l10n.importRetryNowButton, p.retryPendingImports),
          for (final w in p.pendingImports)
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(w.sourceUrl, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink, fontSize: 13)),
                      Text(names[w.playlistId] ?? l10n.importDeletedPlaylistFallback,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink2, fontSize: 12)),
                    ],
                  ),
                ),
                IconButton(tooltip: l10n.commonCancel, icon: Icon(Icons.close_rounded, color: look.ink), onPressed: () => p.removePendingImport(w.id)),
              ],
            ),
        ],
      ),
    );
  }
}
