import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/download_provider.dart';
import '../../providers/music_provider.dart';
import '../../screens/logic/import_flow_mixin.dart';
import '../../screens/search_screen.dart';
import '../../services/remote_track_actions.dart' show formatTrackDuration;
import '../../services/spotify_match.dart';
import '../../services/spotify_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/match_alternatives_sheet.dart';
import '../../services/friendly_error.dart';
import '../skin_page.dart';
import 'gota_character.dart';
import 'gota_icons.dart';
import 'gota_palette.dart';
import 'gota_path.dart';
import 'gota_strings.dart';
import 'gota_widgets.dart';

/// Un solo campo para todo: un enlace se analiza, lo demás se busca.
bool gotaLooksLikeLink(String text) =>
    RegExp(r'^(https?://|www\.|spotify:|(m\.|music\.|open\.)?(youtube|youtu|spotify)\.\w+/)', caseSensitive: false)
        .hasMatch(text.trim());

/// Cuánto se llena Gota: el progreso del trabajo actual, o un poco de tinta
/// mientras todavía no hay bytes que contar.
double gotaDownloadLevel(DownloadPhase phase, double progress) => switch (phase) {
      DownloadPhase.idle => .12,
      DownloadPhase.resolving || DownloadPhase.preparing => .16,
      DownloadPhase.downloading => progress < 0 ? .16 : .16 + progress.clamp(0.0, 1.0) * .8,
      DownloadPhase.saving => 1,
    };

class GotaAdd extends StatefulWidget {
  const GotaAdd({super.key});

  @override
  State<GotaAdd> createState() => _GotaAddState();
}

class _GotaAddState extends State<GotaAdd> with ImportFlowMixin {
  void _submit() {
    final text = urlController.text.trim();
    if (text.isEmpty || isAnalyzing) return;
    if (gotaLooksLikeLink(text)) {
      analyzeUrl();
    } else {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(SearchScreen.route(initialQuery: text));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    final folder = context.select<MusicProvider, String?>((m) => m.libraryRootUri);
    final downloads = context.watch<DownloadProvider>();
    final shell = SkinShellScope.maybeOf(context);
    final busy = downloads.isProcessing;

    return GotaStatusBar(
      onDark: false,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            _TopEdge(tones: tones, dripping: busy),
            _Column(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(GotaStrings.add.of(context), style: GotaType.title(36, tones.text)),
                      ),
                    ),
                    if (tones.character)
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: gotaDownloadLevel(downloads.phase, downloads.progress)),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 500),
                        curve: Curves.easeOut,
                        builder: (_, level, __) => GotaCharacter(
                          GotaPose.vessel,
                          width: 104,
                          level: level,
                          look: busy ? const Offset(0, -4) : const Offset(-3.5, 2),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (folder == null)
              GotaEmpty(
                title: l10n.importNoFolderTitle,
                body: l10n.importNoFolderBody,
                action: GotaPill(GotaStrings.inbox.of(context),
                    icon: GotaIcons.inbox, accent: true, onTap: () => shell?.selectPage(SkinPage.inbox)),
              )
            else
              _Column(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: GuideTarget(
                        GuideTargetId.linkField,
                        child: GotaField(
                          fieldKey: const Key('import_url_field'),
                          controller: urlController,
                          hint: GotaStrings.addHint.of(context),
                          onSubmitted: (_) => _submit(),
                          trailing: Padding(
                            padding: const EdgeInsets.all(5),
                            child: GuideTarget(
                              GuideTargetId.analyzeLink,
                              child: isAnalyzing
                                  ? SizedBox.square(
                                      dimension: 48,
                                      child: Padding(
                                          padding: const EdgeInsets.all(13),
                                          child: CircularProgressIndicator(strokeWidth: 3, color: tones.mark)),
                                    )
                                  : GotaRound(GotaIcons.forward,
                                      key: const Key('analyze_button'),
                                      fill: tones.accent,
                                      color: tones.onAccent,
                                      label: l10n.searchTitle,
                                      onTap: _submit),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          GotaPill(l10n.importPasteTooltip,
                              key: const Key('gota_paste'), icon: GotaIcons.paste, onTap: pasteFromClipboard),
                          GotaPill(GotaStrings.discover.of(context),
                              key: const Key('gota_discover'),
                              icon: GotaIcons.compass,
                              onTap: () => shell?.selectPage(SkinPage.explore)),
                        ],
                      ),
                    ),
                    ..._analysis(tones, l10n),
                    ..._queue(tones, l10n, downloads),
                    ..._waiting(tones, l10n, downloads),
                    if (!downloads.isProcessing &&
                        downloads.queue.isEmpty &&
                        downloads.failures.isEmpty &&
                        downloads.pendingImports.isEmpty &&
                        analyzedKind == null &&
                        errorMessage == null &&
                        !isAnalyzing)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 34, 28, 0),
                        child: Text(GotaStrings.allLanded.of(context), style: GotaType.text(16, tones.muted)),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _analysis(GotaTones tones, AppLocalizations l10n) {
    final progress = matchProgress;
    final track = analyzedTrack, playlist = analyzedPlaylist;
    final spotify = analyzedSpotify, matches = analyzedSpotifyMatches;
    return [
      if (isAnalyzing && progress != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.importMatchingProgress(progress.done, progress.total), style: GotaType.strong(15, tones.text)),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: progress.total == 0 ? null : progress.done / progress.total,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
                color: tones.mark,
                backgroundColor: tones.line,
              ),
            ],
          ),
        ),
      if (errorMessage != null)
        _Notice(
          errorMessage!,
          color: AppColors.danger,
          action: errorIsOffline
              ? GotaPill(l10n.importSaveForLaterButton,
                  key: const Key('save_for_later_button'), icon: GotaIcons.download, onTap: saveForLater)
              : null,
        ),
      if (analyzedKind == ImportUrlKind.video && track != null)
        _Found(
          cover: GotaCover(seed: track.id, artUrl: track.thumbnailUrl, size: 96),
          title: track.title,
          detail: '${track.artist}, ${formatTrackDuration(track.durationSeconds)}',
          onClose: () => setState(clearAnalysis),
          action: GotaPill(l10n.importDownloadButton,
              key: const Key('download_track_button'),
              icon: GotaIcons.playlistAdd,
              accent: true,
              big: true,
              onTap: () => downloadTrack(track)),
        ),
      if (analyzedKind == ImportUrlKind.playlist && playlist != null)
        _Found(
          cover: GotaCover(
              seed: playlist.name,
              artUrl: playlist.entries.isEmpty ? null : playlist.entries.first.thumbnailUrl,
              size: 96),
          title: playlist.name,
          detail: l10n.importVideosCount(playlist.entries.length),
          onClose: () => setState(clearAnalysis),
          action: GotaPill(l10n.importDownloadCountButton(playlist.entries.length),
              key: const Key('download_playlist_button'),
              icon: GotaIcons.playlistAdd,
              accent: true,
              big: true,
              onTap: playlist.entries.isEmpty ? null : () => downloadPlaylist(playlist)),
        ),
      if (analyzedKind == ImportUrlKind.spotify && spotify != null && matches != null)
        ..._spotify(tones, l10n, spotify, matches),
    ];
  }

  List<Widget> _spotify(
      GotaTones tones, AppLocalizations l10n, SpotifyAnalysisResult spotify, List<SpotifyMatch> matches) {
    final good = matches.where((m) => m.isAcceptable).length;
    final doubtful = matches.where((m) => m.isDoubtful).length;
    return [
      _Found(
        cover: GotaCover(seed: spotify.name, artUrl: spotify.thumbnailUrl, size: 96),
        title: spotify.name,
        detail: good == matches.length
            ? l10n.importSpotifyGoodMatchSummary(good, matches.length)
            : l10n.importSpotifyPartialMatchSummary(good, matches.length),
        onClose: () => setState(clearAnalysis),
        action: GotaPill(good == 0 ? l10n.importSpotifyNoMatchesButton : l10n.importDownloadCountButton(good),
            key: const Key('download_spotify_button'),
            icon: GotaIcons.playlistAdd,
            accent: true,
            big: true,
            onTap: good == 0 ? null : () => downloadSpotifyMatches(spotify, matches)),
      ),
      if (spotify.isIncomplete)
        _Notice(
          l10n.importSpotifyIncomplete(spotify.itemsRead ?? spotify.tracks.length, spotify.expectedTotal!),
          key: const Key('spotify_incomplete_notice'),
          color: AppColors.warning,
        ),
      if (doubtful > 0)
        _Notice(l10n.importSpotifyDoubtfulHint(doubtful),
            key: const Key('spotify_doubtful_hint'), color: AppColors.warning),
      const SizedBox(height: 8),
      for (final (i, match) in matches.indexed) _match(l10n, i, match),
    ];
  }

  Widget _match(AppLocalizations l10n, int i, SpotifyMatch match) {
    final (icon, color, label) = switch (spotifyRowStatus(match)) {
      SpotifyRowStatus.good => (GotaIcons.check, AppColors.success, l10n.importMatchGood(match.durationDiffSeconds!)),
      SpotifyRowStatus.review =>
        (GotaIcons.search, AppColors.caution, l10n.importMatchReview(match.durationDiffSeconds!)),
      SpotifyRowStatus.doubtful =>
        (GotaIcons.search, AppColors.warning, l10n.importMatchDoubtful(match.durationDiffSeconds!)),
      SpotifyRowStatus.discarded => (GotaIcons.close, AppColors.ink54, l10n.importMatchDiscarded),
      SpotifyRowStatus.none => (GotaIcons.close, AppColors.danger, l10n.importMatchNone),
    };
    final found = match.youtubeTrack;
    return GotaRow(
      key: Key('spotify_match_row_$i'),
      leading: SizedBox.square(dimension: 40, child: Center(child: GotaIcon(icon, color: color))),
      title: '${match.original.artist} - ${match.original.title}',
      subtitle: '$label: ${found == null ? l10n.importMatchNoResult : '${found.artist} - ${found.title}'}',
      onTap: spotifyMatchIsReviewable(match) ? () => reviewSpotifyMatch(i) : null,
    );
  }

  List<Widget> _queue(GotaTones tones, AppLocalizations l10n, DownloadProvider downloads) {
    final current = downloads.current;
    final waiting = downloads.queue.where((j) => j.queueId != current?.queueId).toList();
    final percent = downloads.progress < 0 ? null : downloads.progress.clamp(0.0, 1.0);
    return [
      if (current != null || waiting.isNotEmpty) ...[
        _Heading(
          current != null ? GotaStrings.downloading.of(context) : l10n.importQueueSectionTitle,
          action: waiting.isEmpty ? null : l10n.importCancelAllButton,
          onAction: downloads.cancelAll,
        ),
        if (current != null)
          GotaRow(
            key: const Key('gota_download_current'),
            leading: GotaRing(
              value: percent ?? .04,
              size: 56,
              child: GotaCover(seed: current.queueId.toString(), artUrl: current.thumbnailUrl, size: 44),
            ),
            title: current.displayTitle,
            subtitle: switch (downloads.phase) {
              DownloadPhase.idle => current.artist,
              DownloadPhase.resolving => l10n.downloadPhaseResolving,
              DownloadPhase.preparing => l10n.downloadPhasePreparing,
              DownloadPhase.downloading => l10n.downloadPhaseDownloading,
              DownloadPhase.saving => l10n.downloadPhaseSaving,
            },
            time: downloads.phase == DownloadPhase.downloading && percent != null
                ? '${(percent * 100).round()} %'
                : null,
            trailing: GotaRound(GotaIcons.close,
                outline: false,
                label: l10n.commonCancel,
                onTap: () => downloads.cancelJob(current.queueId)),
          ),
        for (final job in waiting)
          GotaRow(
            key: ValueKey(job.queueId),
            leading: SizedBox.square(
              dimension: 56,
              child: Center(child: GotaCover(seed: job.queueId.toString(), artUrl: job.thumbnailUrl, size: 44)),
            ),
            title: job.displayTitle,
            subtitle: job.artist.isEmpty ? null : job.artist,
            trailing: GotaRound(GotaIcons.close,
                outline: false, label: l10n.commonCancel, onTap: () => downloads.cancelJob(job.queueId)),
          ),
      ],
      if (downloads.failures.isNotEmpty) ...[
        _Heading(l10n.importFailuresTitle, action: l10n.importDismissButton, onAction: downloads.clearFailures),
        for (final failure in downloads.failures)
          _Notice(
            [
              failure.error != null ? localizedFriendlyError(l10n, failure.error!).message : failure.message,
              if (failure.code != null) l10n.errorCodeLine(failure.code!),
            ].join('\n'),
            title: failure.title,
            color: failure.retryAfterSeconds != null ? AppColors.caution : AppColors.danger,
          ),
      ],
    ];
  }

  List<Widget> _waiting(GotaTones tones, AppLocalizations l10n, DownloadProvider downloads) {
    if (downloads.pendingImports.isEmpty) return const [];
    final names = {for (final p in context.read<MusicProvider>().playlists) p.id: p.name};
    return [
      _Heading(l10n.importWaitlistTitle,
          action: l10n.importRetryNowButton, onAction: () => downloads.retryPendingImports()),
      for (final pending in downloads.pendingImports)
        GotaRow(
          leading: const SizedBox.square(dimension: 44, child: Center(child: GotaIcon(GotaIcons.link))),
          title: pending.sourceUrl,
          subtitle: names[pending.playlistId] ?? l10n.importDeletedPlaylistFallback,
          trailing: GotaRound(GotaIcons.close,
              outline: false, label: l10n.commonDelete, onTap: () => downloads.removePendingImport(pending.id)),
        ),
    ];
  }
}

class _Column extends StatelessWidget {
  const _Column({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: child));
}

/// Borde de tinta; con descargas en marcha, gotea.
class _TopEdge extends StatelessWidget {
  const _TopEdge({required this.tones, required this.dripping});
  final GotaTones tones;
  final bool dripping;

  @override
  Widget build(BuildContext context) {
    if (!dripping || MediaQuery.disableAnimationsOf(context)) {
      return CustomPaint(size: const Size(double.infinity, 26), painter: _EdgePainter(tones.ink, dripping ? .3 : null));
    }
    return RepaintBoundary(
      child: SizedBox(
        height: 26,
        child: OverflowBox(
          alignment: Alignment.topCenter,
          maxHeight: 130,
          child: IgnorePointer(
            child: GotaLoop(
              running: true,
              period: const Duration(milliseconds: 2400),
              reverse: false,
              builder: (_, loop) => AnimatedBuilder(
                animation: loop,
                builder: (_, __) => CustomPaint(
                    size: const Size(double.infinity, 130), painter: _EdgePainter(tones.ink, loop.value)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EdgePainter extends CustomPainter {
  const _EdgePainter(this.color, this.phase);
  final Color color;
  final double? phase;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 6.5), paint);
    final phase = this.phase;
    if (phase == null) return;
    // Cae a la izquierda del personaje, sobre el margen del título.
    final x = size.width / 2;
    final grow = phase < .6 ? phase / .6 : 1 - (phase - .6) / .4 * .7;
    canvas.drawPath(drip(x, 6, 5, 8 + 14 * grow, 9), paint);
    if (phase > .6 && size.height > 40) {
      final fall = (phase - .6) / .4;
      canvas.drawCircle(Offset(x, 24 + 90 * fall * fall), 4.5 * (1 - fall * .5),
          Paint()..color = color.withValues(alpha: 1 - fall));
    }
  }

  @override
  bool shouldRepaint(_EdgePainter old) => old.phase != phase || old.color != color;
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 26, 16, 6),
      child: Row(
        children: [
          Expanded(child: Text(text, style: GotaType.heading(21, tones.text))),
          if (action != null) GotaPill(action!, onTap: onAction),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {super.key, this.title, required this.color, this.action});
  final String text;
  final String? title;
  final Color color;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: color, width: 1.8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null)
              Text(title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: GotaType.strong(16, tones.text)),
            Text(text, style: GotaType.text(15, tones.text)),
            if (action != null) Padding(padding: const EdgeInsets.only(top: 12), child: action),
          ],
        ),
      ),
    );
  }
}

/// Lo que se encontró en el enlace, listo para descargar.
class _Found extends StatelessWidget {
  const _Found(
      {required this.cover, required this.title, required this.detail, required this.action, required this.onClose});
  final Widget cover;
  final String title;
  final String detail;
  final Widget action;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              cover,
              const SizedBox(width: 16),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          maxLines: 3, overflow: TextOverflow.ellipsis, style: GotaType.heading(20, tones.text)),
                      const SizedBox(height: 4),
                      Text(detail, style: GotaType.text(15, tones.muted)),
                    ],
                  ),
                ),
              ),
              GotaRound(GotaIcons.close, outline: false, label: GotaStrings.close.of(context), onTap: onClose),
            ],
          ),
          const SizedBox(height: 14),
          GuideTarget(GuideTargetId.addLinkToPlaylist, child: action),
        ],
      ),
    );
  }
}
