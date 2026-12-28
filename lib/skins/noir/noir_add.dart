import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/download_provider.dart';
import '../../providers/music_provider.dart';
import '../../screens/logic/import_flow_mixin.dart';
import '../../services/download_source.dart';
import '../../services/friendly_error.dart';
import '../../services/spotify_match.dart';
import '../../services/spotify_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/download_progress_card.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/match_alternatives_sheet.dart';
import '../skin_page.dart';
import 'noir_art.dart';
import 'noir_icons.dart';
import 'noir_shell.dart';
import 'noir_strings.dart';
import 'noir_style.dart';
import 'noir_widgets.dart';

/// Añadir con un enlace, y la cola de descargas.
class NoirAdd extends StatefulWidget {
  const NoirAdd({super.key});

  @override
  State<NoirAdd> createState() => _NoirAddState();
}

class _NoirAddState extends State<NoirAdd> with ImportFlowMixin {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final music = context.watch<MusicProvider>();
    final downloads = context.watch<DownloadProvider>();
    final current = downloads.current;
    final queue = [for (final j in downloads.queue) if (j.queueId != current?.queueId) j];
    return NoirBackdrop(
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 620;
          final side = wide ? ((box.maxWidth - 700) / 2).clamp(32.0, 400.0) : kNoirGutter;
          final pad = EdgeInsets.symmetric(horizontal: side);
          final word = NoirStrings.addWord.of(context);
          return CustomScrollView(slivers: [
            SliverPadding(
              padding: pad.copyWith(top: wide ? 26 : 22),
              sliver: SliverList.list(children: [
                NoirHeadline(wide ? word.replaceAll('\n', ' ') : word, NoirStrings.addAccent.of(context)),
                const SizedBox(height: 9),
                Text(NoirStrings.addBody.of(context), style: noirSans(15, color: NoirColors.soft, height: 1.27)),
                const SizedBox(height: 18),
                if (music.libraryRootUri == null)
                  NoirEmpty(
                    title: l10n.importNoFolderTitle,
                    body: l10n.importNoFolderBody,
                    action: NoirButton(NoirStrings.inbox.of(context),
                        glyph: NoirGlyph.inbox, onTap: () => SkinShellScope.of(context).selectPage(SkinPage.inbox)),
                  )
                else ...[
                  _field(l10n),
                  const SizedBox(height: 14),
                  if (isAnalyzing && matchProgress != null) ...[
                    Text(l10n.importMatchingProgress(matchProgress!.done, matchProgress!.total),
                        style: noirSans(13, color: NoirColors.soft)),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: matchProgress!.done / matchProgress!.total),
                    const SizedBox(height: 14),
                  ],
                  if (errorMessage != null) _error(l10n),
                  if (analyzedKind == ImportUrlKind.video && analyzedTrack != null) _track(l10n, analyzedTrack!),
                  if (analyzedKind == ImportUrlKind.playlist && analyzedPlaylist != null)
                    _playlist(l10n, analyzedPlaylist!),
                ],
              ]),
            ),
            if (music.libraryRootUri != null &&
                analyzedKind == ImportUrlKind.spotify &&
                analyzedSpotify != null &&
                analyzedSpotifyMatches != null)
              ..._spotify(l10n, analyzedSpotify!, analyzedSpotifyMatches!, pad),
            if (current != null)
              SliverPadding(
                padding: pad.copyWith(bottom: 12),
                sliver: SliverToBoxAdapter(
                  child: DownloadProgressCard(
                    title: current.displayTitle,
                    subtitle: current.artist,
                    phase: downloads.phase,
                    progress: downloads.progress,
                    queueRemaining: queue.length,
                    onCancel: () => downloads.cancelJob(current.queueId),
                    onCancelAll: downloads.cancelAll,
                  ),
                ),
              ),
            if (queue.isNotEmpty) ...[
              SliverPadding(
                padding: pad,
                sliver: SliverToBoxAdapter(
                    child: _title(l10n.importQueueSectionTitle, l10n.importCancelAllButton, downloads.cancelAll)),
              ),
              SliverPadding(
                padding: pad,
                sliver: SliverList.builder(
                  itemCount: queue.length,
                  itemBuilder: (context, i) => NoirRow(
                    key: ValueKey(queue[i].queueId),
                    leading: NoirCover(url: queue[i].thumbnailUrl, seed: queue[i].displayTitle, size: 42, radius: 8),
                    title: queue[i].displayTitle,
                    subtitle: queue[i].artist,
                    trailing: [_dismiss(l10n.commonCancel, () => downloads.cancelJob(queue[i].queueId))],
                  ),
                ),
              ),
            ],
            if (downloads.failures.isNotEmpty) ...[
              SliverPadding(
                padding: pad.copyWith(top: 12),
                sliver: SliverToBoxAdapter(
                    child: _title(l10n.importFailuresTitle, l10n.importDismissButton, downloads.clearFailures)),
              ),
              SliverPadding(
                padding: pad,
                sliver: SliverList.builder(
                  itemCount: downloads.failures.length,
                  itemBuilder: (context, i) => _failure(l10n, downloads.failures[i]),
                ),
              ),
            ],
            if (downloads.pendingImports.isNotEmpty)
              SliverPadding(
                padding: pad.copyWith(top: 12),
                sliver: SliverList.list(children: [
                  _title(l10n.importWaitlistTitle, l10n.importRetryNowButton, downloads.retryPendingImports),
                  for (final p in downloads.pendingImports)
                    NoirRow(
                      leading: SizedBox.square(
                          dimension: 42,
                          child: Center(
                              child: NoirIcon(p.isPlaylist ? NoirGlyph.queue : NoirGlyph.link, color: NoirColors.soft))),
                      title: p.sourceUrl,
                      subtitle: '→ ${music.playlists.where((x) => x.id == p.playlistId).firstOrNull?.name ?? l10n.importDeletedPlaylistFallback}',
                      trailing: [_dismiss(l10n.commonCancel, () => downloads.removePendingImport(p.id))],
                    ),
                ]),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ]);
        }),
      ),
    );
  }

  Widget _dismiss(String label, VoidCallback onTap) =>
      NoirIconButton(NoirGlyph.close, size: 17, color: NoirColors.soft, label: label, onTap: onTap);

  Widget _title(String title, String action, VoidCallback onTap) => NoirSection(title,
      trailing: TextButton(onPressed: onTap, child: Text(action, style: noirSans(13, color: AppTheme.primaryLight))));

  Widget _field(AppLocalizations l10n) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GuideTarget(
          GuideTargetId.linkField,
          child: TextField(
            key: const Key('import_url_field'),
            controller: urlController,
            keyboardType: TextInputType.url,
            autocorrect: false,
            style: noirSans(15),
            onSubmitted: (_) => analyzeUrl(),
            decoration: noirField(
              l10n.importUrlHint,
              prefix: NoirIcon(NoirGlyph.link, size: 20, color: AppTheme.primaryLight),
              suffix: IconButton(
                icon: const Icon(Icons.content_paste_rounded, size: 18, color: NoirColors.soft),
                tooltip: l10n.importPasteTooltip,
                onPressed: pasteFromClipboard,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        GuideTarget(
          GuideTargetId.analyzeLink,
          child: isAnalyzing
              ? const SizedBox(
                  height: 46,
                  child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))))
              : NoirButton(NoirStrings.analyze.of(context),
                  key: const Key('analyze_button'), glyph: NoirGlyph.search, expand: true, onTap: analyzeUrl),
        ),
      ]);

  Widget _box({required Widget child, Color? border}) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: NoirColors.card,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: border ?? NoirColors.line)),
        child: child,
      );

  Widget _error(AppLocalizations l10n) => _box(
        border: AppColors.danger.withValues(alpha: .4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(liveRegion: true, child: Text(errorMessage!, style: noirSans(13.5, color: AppColors.danger, height: 1.35))),
          if (errorIsOffline) ...[
            const SizedBox(height: 12),
            NoirButton(l10n.importSaveForLaterButton,
                key: const Key('save_for_later_button'), glyph: NoirGlyph.clock, filled: false, onTap: saveForLater),
          ],
        ]),
      );

  Widget _summary(String? url, String seed, String title, String subtitle) => Row(children: [
        NoirCover(url: url, seed: seed, size: 64, radius: 11),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: noirSerif(21, height: 1.12)),
            const SizedBox(height: 5),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(13, color: NoirColors.soft)),
          ]),
        ),
      ]);

  Widget _accept(Key key, String label, VoidCallback? onTap) => GuideTarget(GuideTargetId.addLinkToPlaylist,
      child: NoirButton(label, key: key, glyph: NoirGlyph.addToList, expand: true, onTap: onTap));

  Widget _track(AppLocalizations l10n, RemoteTrack track) => _box(
        child: Column(children: [
          _summary(track.thumbnailUrl, track.id, track.title,
              '${track.artist} · ${noirClock(Duration(seconds: track.durationSeconds))}'),
          const SizedBox(height: 14),
          _accept(const Key('download_track_button'), l10n.importDownloadButton, () => downloadTrack(track)),
        ]),
      );

  Widget _playlist(AppLocalizations l10n, RemotePlaylist playlist) => _box(
        child: Column(children: [
          _summary(null, playlist.name, playlist.name, l10n.importVideosCount(playlist.entries.length)),
          const SizedBox(height: 14),
          _accept(const Key('download_playlist_button'), l10n.importDownloadCountButton(playlist.entries.length),
              playlist.entries.isEmpty ? null : () => downloadPlaylist(playlist)),
        ]),
      );

  /// Cada pista de Spotify con lo que se encontró para ella, antes de bajar nada.
  List<Widget> _spotify(
      AppLocalizations l10n, SpotifyAnalysisResult spotify, List<SpotifyMatch> matches, EdgeInsets pad) {
    final good = matches.where((m) => m.isAcceptable).length;
    final doubtful = matches.where((m) => m.isDoubtful).length;
    return [
      SliverPadding(
        padding: pad,
        sliver: SliverList.list(children: [
          _summary(spotify.thumbnailUrl, spotify.name, spotify.name,
              ['Spotify', if (spotify.subtitle != null) spotify.subtitle!].join(' · ')),
          if (spotify.isIncomplete)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                l10n.importSpotifyIncomplete(spotify.itemsRead ?? spotify.tracks.length, spotify.expectedTotal!),
                key: const Key('spotify_incomplete_notice'),
                style: noirSans(13, color: AppColors.warning, height: 1.3),
              ),
            ),
          const SizedBox(height: 14),
          _accept(
              const Key('download_spotify_button'),
              good == 0 ? l10n.importSpotifyNoMatchesButton : l10n.importDownloadCountButton(good),
              good == 0 ? null : () => downloadSpotifyMatches(spotify, matches)),
          const SizedBox(height: 10),
          Text(
              good == matches.length
                  ? l10n.importSpotifyGoodMatchSummary(good, matches.length)
                  : l10n.importSpotifyPartialMatchSummary(good, matches.length),
              style: noirSans(12.5, color: NoirColors.soft)),
          if (doubtful > 0)
            Text(l10n.importSpotifyDoubtfulHint(doubtful),
                key: const Key('spotify_doubtful_hint'), style: noirSans(12.5, color: AppColors.warning)),
          const SizedBox(height: 6),
        ]),
      ),
      SliverPadding(
        padding: pad.copyWith(bottom: 16),
        sliver: SliverList.builder(
          itemCount: matches.length,
          itemBuilder: (context, i) {
            final match = matches[i];
            final (color, status) = switch (spotifyRowStatus(match)) {
              SpotifyRowStatus.good => (AppColors.success, l10n.importMatchGood(match.durationDiffSeconds!)),
              SpotifyRowStatus.review => (AppColors.caution, l10n.importMatchReview(match.durationDiffSeconds!)),
              SpotifyRowStatus.doubtful => (AppColors.warning, l10n.importMatchDoubtful(match.durationDiffSeconds!)),
              SpotifyRowStatus.discarded => (NoirColors.faint, l10n.importMatchDiscarded),
              SpotifyRowStatus.none => (AppColors.danger, l10n.importMatchNone),
            };
            final found = match.youtubeTrack;
            return NoirRow(
              key: Key('spotify_match_row_$i'),
              title: '${match.original.artist} - ${match.original.title}',
              subtitle: found == null ? l10n.importMatchNoResult : '→ ${found.artist} - ${found.title}',
              onTap: spotifyMatchIsReviewable(match) ? () => reviewSpotifyMatch(i) : null,
              trailing: [
                const SizedBox(width: 8),
                Text(status, style: noirSans(12, color: color, weight: FontWeight.w600)),
              ],
            );
          },
        ),
      ),
    ];
  }

  Widget _failure(AppLocalizations l10n, DownloadFailure failure) {
    // Un aviso de cuota no es un fallo: la descarga se reintentará sola.
    final color = failure.retryAfterSeconds != null ? AppColors.caution : AppColors.danger;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 5, right: 12),
          child: Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(failure.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(14)),
            Text(failure.error != null ? localizedFriendlyError(l10n, failure.error!).message : failure.message,
                style: noirSans(12.5, color: color, height: 1.3)),
            if (failure.code != null)
              Text(l10n.errorCodeLine(failure.code!), style: noirSans(11.5, color: NoirColors.faint)),
          ]),
        ),
      ]),
    );
  }
}
