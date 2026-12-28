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
import '../../widgets/download_progress_card.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/match_alternatives_sheet.dart';
import '../skin_page.dart';
import 'bastidor_strings.dart';
import 'explore_page.dart';
import 'folder_page.dart';
import 'rack_now.dart';
import 'rack_kit.dart';
import 'rack_look.dart';

/// Añadir: la entrada para enlaces, la puerta a Explorar y lo que se descarga.
class AddPage extends StatefulWidget {
  const AddPage({super.key});

  @override
  State<AddPage> createState() => _AddPageState();
}

class _AddPageState extends State<AddPage> with ImportFlowMixin {
  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    final hasFolder = context.select<MusicProvider, bool>((m) => m.libraryRootUri != null);
    final desktop = SkinShellScope.maybeOf(context)?.isDesktop ?? false;
    final gap = SizedBox(height: look.gap);
    return SafeArea(
      bottom: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RackHeader(title: BastidorStrings.add.of(context)),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(look.margin, 0, look.margin, look.margin + 12),
            children: [
              if (hasFolder)
                _entry(look, l10n)
              else
                RackNotice(
                  icon: Icons.folder_off_sharp,
                  title: l10n.importNoFolderTitle,
                  body: l10n.importNoFolderBody,
                  actions: [
                    RackKey(
                      icon: Icons.inbox_sharp,
                      label: BastidorStrings.inbox.of(context),
                      primary: true,
                      onPressed: () => SkinShellScope.maybeOf(context)?.selectPage(SkinPage.inbox),
                    ),
                  ],
                ),
              if (hasFolder) ...[
                if (errorMessage != null) ...[gap, _error(look, l10n)],
                if (analyzedKind == ImportUrlKind.video && analyzedTrack != null) ...[
                  gap,
                  _found(
                    look,
                    title: analyzedTrack!.title,
                    subtitle: '${analyzedTrack!.artist}, ${clockOf(analyzedTrack!.durationSeconds)}',
                    cover: analyzedTrack!.thumbnailUrl,
                    action: RackKey(
                      key: const Key('download_track_button'),
                      icon: Icons.playlist_add_sharp,
                      label: l10n.importDownloadButton,
                      primary: true,
                      height: 50,
                      onPressed: () => downloadTrack(analyzedTrack!),
                    ),
                  ),
                ],
                if (analyzedKind == ImportUrlKind.playlist && analyzedPlaylist != null) ...[
                  gap,
                  _playlist(look, l10n, analyzedPlaylist!),
                ],
                if (analyzedKind == ImportUrlKind.spotify &&
                    analyzedSpotify != null &&
                    analyzedSpotifyMatches != null) ...[
                  gap,
                  _spotify(look, l10n, analyzedSpotify!, analyzedSpotifyMatches!),
                ],
              ],
              if (!desktop) ...[gap, const _TunerPlate()],
              if (hasFolder) ...[_queue(look, l10n), _pending(look, l10n)],
            ],
          ),
        ),
      ]),
    );
  }

  Widget _entry(RackLook look, AppLocalizations l10n) {
    final p = look.paint;
    return RackPanel(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(BastidorStrings.inputTitle.of(context), style: RackType.title(p.ink, size: 20)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: GuideTarget(
              GuideTargetId.linkField,
              child: RackField(
                fieldKey: const Key('import_url_field'),
                controller: urlController,
                hint: 'https://',
                icon: Icons.link_sharp,
                keyboardType: TextInputType.url,
                clearTooltip: BastidorStrings.clear.of(context),
                onSubmitted: (_) => analyzeUrl(),
              ),
            ),
          ),
          const SizedBox(width: 6),
          RackKey(
            key: const Key('bastidor_paste'),
            icon: Icons.content_paste_sharp,
            tooltip: l10n.importPasteTooltip,
            height: 50,
            padding: EdgeInsets.zero,
            onPressed: pasteFromClipboard,
          ),
        ]),
        const SizedBox(height: 8),
        GuideTarget(
          GuideTargetId.analyzeLink,
          child: RackKey(
            key: const Key('analyze_button'),
            icon: Icons.search_sharp,
            label: BastidorStrings.analyze.of(context),
            primary: true,
            height: 50,
            onPressed: isAnalyzing ? null : analyzeUrl,
          ),
        ),
        if (isAnalyzing) ...[
          const SizedBox(height: 12),
          if (matchProgress case final m?) ...[
            Text(l10n.importMatchingProgress(m.done, m.total), style: RackType.body(p.ink2)),
            const SizedBox(height: 6),
          ],
          LinearProgressIndicator(
            value: matchProgress == null ? null : matchProgress!.done / matchProgress!.total,
            minHeight: 4,
            color: p.ink,
            backgroundColor: p.line,
          ),
        ],
      ]),
    );
  }

  Widget _error(RackLook look, AppLocalizations l10n) {
    final p = look.paint;
    return RackPanel(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.error_outline_sharp, color: p.danger, size: 22),
          const SizedBox(width: 10),
          Expanded(child: Text(errorMessage!, style: RackType.body(p.ink, size: 14.5))),
        ]),
        if (errorIsOffline) ...[
          const SizedBox(height: 10),
          RackKey(
            key: const Key('save_for_later_button'),
            icon: Icons.schedule_sharp,
            label: l10n.importSaveForLaterButton,
            onPressed: saveForLater,
          ),
        ],
      ]),
    );
  }

  /// Lo encontrado: portada, nombre y la tecla de añadir.
  Widget _found(RackLook look,
      {required String title,
      required String subtitle,
      required String cover,
      List<Widget> extra = const [],
      required Widget action}) {
    final p = look.paint;
    return RackPanel(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          RackCover(url: cover, title: title, size: 64),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: RackType.title(p.ink, size: 19)),
              const SizedBox(height: 3),
              Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: RackType.body(p.ink2)),
            ]),
          ),
        ]),
        ...extra,
        const SizedBox(height: 12),
        GuideTarget(GuideTargetId.addLinkToPlaylist, child: action),
      ]),
    );
  }

  Widget _playlist(RackLook look, AppLocalizations l10n, RemotePlaylist playlist) => _found(
        look,
        title: playlist.name,
        subtitle: l10n.importVideosCount(playlist.entries.length),
        cover: '',
        action: RackKey(
          key: const Key('download_playlist_button'),
          icon: Icons.playlist_add_sharp,
          label: l10n.importDownloadCountButton(playlist.entries.length),
          primary: true,
          height: 50,
          onPressed: playlist.entries.isEmpty ? null : () => downloadPlaylist(playlist),
        ),
      );

  Widget _spotify(RackLook look, AppLocalizations l10n, SpotifyAnalysisResult spotify, List<SpotifyMatch> matches) {
    final p = look.paint;
    final good = matches.where((m) => m.isAcceptable).length;
    final doubtful = matches.where((m) => m.isDoubtful).length;
    return _found(
      look,
      title: spotify.name,
      subtitle: spotify.subtitle ?? 'Spotify',
      cover: spotify.thumbnailUrl ?? '',
      extra: [
        if (spotify.isIncomplete)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              l10n.importSpotifyIncomplete(spotify.itemsRead ?? spotify.tracks.length, spotify.expectedTotal!),
              key: const Key('spotify_incomplete_notice'),
              style: RackType.body(p.warning),
            ),
          ),
        const SizedBox(height: 10),
        for (final (i, m) in matches.indexed)
          _MatchRow(
            key: Key('spotify_match_row_$i'),
            match: m,
            onTap: spotifyMatchIsReviewable(m) ? () => reviewSpotifyMatch(i) : null,
          ),
        const SizedBox(height: 6),
        Text(
          good == matches.length
              ? l10n.importSpotifyGoodMatchSummary(good, matches.length)
              : l10n.importSpotifyPartialMatchSummary(good, matches.length),
          style: RackType.body(p.ink2, size: 13),
        ),
        if (doubtful > 0)
          Text(l10n.importSpotifyDoubtfulHint(doubtful),
              key: const Key('spotify_doubtful_hint'), style: RackType.body(p.warning, size: 13)),
      ],
      action: RackKey(
        key: const Key('download_spotify_button'),
        icon: Icons.playlist_add_sharp,
        label: good == 0 ? l10n.importSpotifyNoMatchesButton : l10n.importDownloadCountButton(good),
        primary: true,
        height: 50,
        onPressed: good == 0 ? null : () => downloadSpotifyMatches(spotify, matches),
      ),
    );
  }

  Widget _title(RackLook look, String text, {String? action, VoidCallback? onAction}) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 6),
        child: Row(children: [
          Expanded(child: Text(text, style: RackType.title(look.paint.ink, size: 20))),
          if (action != null) RackKey(label: action, height: 44, onPressed: onAction),
        ]),
      );

  Widget _queue(RackLook look, AppLocalizations l10n) {
    final p = look.paint;
    final downloads = context.watch<DownloadProvider>();
    final current = downloads.current;
    final waiting = [
      for (final j in downloads.queue)
        if (j.queueId != current?.queueId) j,
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (current != null || waiting.isNotEmpty)
        _title(look, BastidorStrings.downloads.of(context),
            action: current == null ? l10n.importCancelAllButton : null, onAction: downloads.cancelAll),
      if (current != null)
        DownloadProgressCard(
          title: current.displayTitle,
          subtitle: current.artist,
          phase: downloads.phase,
          progress: downloads.progress,
          queueRemaining: waiting.length,
          onCancel: () => downloads.cancelJob(current.queueId),
          onCancelAll: downloads.cancelAll,
        ),
      for (final job in waiting)
        Padding(
          padding: EdgeInsets.only(top: look.gap / 2),
          child: SongRow(
            title: job.displayTitle,
            artist: job.artist,
            seconds: 0,
            coverUrl: job.thumbnailUrl,
            trailing: IconButton(
              tooltip: '${l10n.commonCancel}: ${job.displayTitle}',
              icon: Icon(Icons.close_sharp, color: p.ink2),
              onPressed: () => downloads.cancelJob(job.queueId),
            ),
          ),
        ),
      if (downloads.failures.isNotEmpty) ...[
        _title(look, l10n.importFailuresTitle,
            action: l10n.importDismissButton, onAction: downloads.clearFailures),
        for (final f in downloads.failures)
          Padding(
            padding: EdgeInsets.only(bottom: look.gap / 2),
            child: RackPanel(
              padding: const EdgeInsets.all(12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(
                  f.retryAfterSeconds != null
                      ? Icons.hourglass_bottom_sharp
                      : f.permanent
                          ? Icons.block_sharp
                          : Icons.wifi_off_sharp,
                  color: f.retryAfterSeconds != null ? p.caution : p.danger,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(f.title,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.row(p.ink, size: 16)),
                    Text(f.error != null ? localizedFriendlyError(l10n, f.error!).message : f.message,
                        style: RackType.body(p.ink2, size: 13)),
                    if (f.code != null)
                      Text(l10n.errorCodeLine(f.code!), style: RackType.body(p.ink2, size: 12)),
                  ]),
                ),
              ]),
            ),
          ),
      ],
    ]);
  }

  Widget _pending(RackLook look, AppLocalizations l10n) {
    final downloads = context.watch<DownloadProvider>();
    if (downloads.pendingImports.isEmpty) return const SizedBox.shrink();
    final playlists = context.watch<MusicProvider>().playlists;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title(look, l10n.importWaitlistTitle,
          action: l10n.importRetryNowButton, onAction: downloads.retryPendingImports),
      for (final item in downloads.pendingImports)
        Padding(
          padding: EdgeInsets.only(bottom: look.gap / 2),
          child: SongRow(
            title: item.sourceUrl,
            artist: playlists.where((e) => e.id == item.playlistId).firstOrNull?.name ??
                l10n.importDeletedPlaylistFallback,
            seconds: 0,
            trailing: IconButton(
              tooltip: BastidorStrings.removeModule.of(context),
              icon: Icon(Icons.close_sharp, color: look.paint.ink2),
              onPressed: () => downloads.removePendingImport(item.id),
            ),
          ),
        ),
    ]);
  }
}

class _MatchRow extends StatelessWidget {
  final SpotifyMatch match;
  final VoidCallback? onTap;
  const _MatchRow({super.key, required this.match, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final l10n = AppLocalizations.of(context)!;
    final (icon, color, label) = switch (spotifyRowStatus(match)) {
      SpotifyRowStatus.good => (Icons.check_sharp, p.success, l10n.importMatchGood(match.durationDiffSeconds!)),
      SpotifyRowStatus.review =>
        (Icons.warning_amber_sharp, p.caution, l10n.importMatchReview(match.durationDiffSeconds!)),
      SpotifyRowStatus.doubtful =>
        (Icons.help_outline_sharp, p.warning, l10n.importMatchDoubtful(match.durationDiffSeconds!)),
      SpotifyRowStatus.discarded => (Icons.block_sharp, p.ink2, l10n.importMatchDiscarded),
      SpotifyRowStatus.none => (Icons.block_sharp, p.danger, l10n.importMatchNone),
    };
    final track = match.youtubeTrack;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Row(children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${match.original.artist} - ${match.original.title}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.label(p.ink, size: 13.5)),
              Text(track == null ? l10n.importMatchNoResult : '${track.artist} - ${track.title}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.body(p.ink2, size: 12.5)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(label, style: RackType.label(color)),
          if (onTap != null) Icon(Icons.chevron_right_sharp, color: p.ink2, size: 20),
        ]),
      ),
    );
  }
}

/// La radio de Explorar, apagada: tocarla la abre.
class _TunerPlate extends StatelessWidget {
  const _TunerPlate();

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    return RackPanel(
      child: Semantics(
        button: true,
        child: InkWell(
          key: const Key('bastidor_open_explore'),
          onTap: () => SkinShellScope.maybeOf(context)?.selectPage(SkinPage.explore),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 10),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(BastidorStrings.tuner.of(context), style: RackType.title(p.ink, size: 20)),
                    const SizedBox(height: 3),
                    Text(BastidorStrings.tunerBody.of(context), style: RackType.body(p.ink2)),
                  ]),
                ),
                Icon(Icons.chevron_right_sharp, color: p.ink),
              ]),
            ),
            SizedBox(height: 34, child: CustomPaint(painter: TunerTicks(p.well, p.wellInk2, p.lamp))),
          ]),
        ),
      ),
    );
  }
}
