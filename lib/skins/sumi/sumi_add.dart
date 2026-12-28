import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/download_provider.dart';
import '../../providers/music_provider.dart';
import '../../screens/logic/import_flow_mixin.dart';
import '../../screens/now_playing_screen.dart' show SmartAlbumArt;
import '../../screens/search_screen.dart';
import '../../services/download_source.dart';
import '../../services/friendly_error.dart';
import '../../services/spotify_match.dart';
import '../../services/spotify_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/download_progress_card.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/match_alternatives_sheet.dart';
import '../skin_page.dart';
import 'sumi_look.dart';
import 'sumi_parts.dart';
import 'sumi_print.dart';
import 'sumi_strings.dart';

class SumiAdd extends StatefulWidget {
  final SpotifyService? spotifyService;
  const SumiAdd({super.key, this.spotifyService});
  @override
  State<SumiAdd> createState() => _SumiAddState();
}

class _SumiAddState extends State<SumiAdd> with ImportFlowMixin {
  @override
  late final SpotifyService spotifyService = widget.spotifyService ?? SpotifyService();

  @override
  Widget build(BuildContext context) {
    final hasFolder = context.watch<MusicProvider>().libraryRootUri != null;
    final l10n = AppLocalizations.of(context)!;
    final look = SumiLook.of(context), paper = look.paper;
    return SumiBook(
      plateColor: paper.of(SumiEarth.arena).field,
      plate: (context, {required open}) => _plate(look, open),
      slivers: (context, {required open}) => [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(sumiGutter, open ? 26 : 18, sumiGutter, 0),
          sliver: SliverList.list(children: [
            if (!hasFolder) ...[
              Text(l10n.importNoFolderTitle, style: sumiTitle(22, paper.text)),
              const SizedBox(height: 8),
              Text(l10n.importNoFolderBody, style: sumiText(17, paper.text2, height: 1.35)),
              const SizedBox(height: 18),
              SumiButton(l10n.settingsChooseFolder,
                  filled: true, onTap: () => SkinShellScope.maybeOf(context)?.selectPage(SkinPage.inbox)),
            ] else ...[
              GuideTarget(
                GuideTargetId.linkField,
                child: SumiField(
                  fieldKey: const Key('import_url_field'),
                  controller: urlController,
                  hint: SumiStrings.linkHint.of(context),
                  keyboardType: TextInputType.url,
                  onSubmitted: (_) => analyzeUrl(),
                  trailing: Tooltip(
                    message: l10n.importPasteTooltip,
                    child: TextButton(onPressed: pasteFromClipboard, child: Text(SumiStrings.paste.of(context))),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              GuideTarget(
                GuideTargetId.analyzeLink,
                child: SumiButton(SumiStrings.search.of(context),
                    key: const Key('analyze_button'),
                    filled: true,
                    busy: isAnalyzing,
                    onTap: isAnalyzing ? null : analyzeUrl),
              ),
              const SizedBox(height: 6),
              SumiLine(SumiStrings.findByName.of(context),
                  glyph: SumiGlyph.lupa, onTap: () => Navigator.of(context).push(SearchScreen.route())),
              SumiLine(l10n.inboxTitle,
                  note: SumiStrings.inboxNote.of(context),
                  glyph: SumiGlyph.bandeja,
                  onTap: () => SkinShellScope.maybeOf(context)?.selectPage(SkinPage.inbox)),
              const SizedBox(height: 10),
              if (isAnalyzing && matchProgress != null) ...[
                Text(l10n.importMatchingProgress(matchProgress!.done, matchProgress!.total),
                    style: sumiText(16, paper.text2)),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                    value: matchProgress!.total == 0 ? null : matchProgress!.done / matchProgress!.total,
                    minHeight: 3,
                    color: paper.text,
                    backgroundColor: paper.line),
                const SizedBox(height: 14),
              ],
              if (errorMessage != null) _error(l10n, paper),
              if (analyzedKind == ImportUrlKind.video && analyzedTrack != null) _track(l10n, paper, analyzedTrack!),
              if (analyzedKind == ImportUrlKind.playlist && analyzedPlaylist != null)
                _playlist(l10n, paper, analyzedPlaylist!),
              if (analyzedKind == ImportUrlKind.spotify && analyzedSpotify != null && analyzedSpotifyMatches != null)
                _spotify(l10n, paper, analyzedSpotify!, analyzedSpotifyMatches!),
              const _Queue(),
            ],
          ]),
        ),
      ],
    );
  }

  Widget _plate(SumiLook look, bool open) {
    final title = Padding(
      padding: const EdgeInsets.fromLTRB(sumiGutter, 24, sumiGutter, 0),
      child: Semantics(
        header: true,
        child: Text(SumiStrings.bring.of(context),
            // Más grande taparía el dibujo.
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.05),
            style: sumiTitle(34, sumiInk)),
      ),
    );
    if (open) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        title,
        Expanded(
          child: SumiPrint(
              print: 'vuelo', earth: SumiEarth.arena, look: look, inset: const EdgeInsets.fromLTRB(8, 8, 8, 0)),
        ),
      ]);
    }
    final top = MediaQuery.paddingOf(context).top;
    return SumiPaperBox(
      color: look.paper.of(SumiEarth.arena).field,
      child: ClipRect(
        child: SizedBox(
          height: top + 318,
          child: Stack(children: [
            Positioned.fill(
              child: SumiPrint(
                print: 'vuelo',
                earth: SumiEarth.arena,
                look: look,
                alignment: Alignment.bottomRight,
                inset: EdgeInsets.only(top: top + 14, right: -20, bottom: -34),
              ),
            ),
            Positioned(top: top, left: 0, right: 0, child: title),
          ]),
        ),
      ),
    );
  }

  Widget _error(AppLocalizations l10n, SumiPaper paper) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(errorMessage!, style: sumiText(17, AppColors.danger, height: 1.35)),
          if (errorIsOffline) ...[
            const SizedBox(height: 12),
            SumiButton(l10n.importSaveForLaterButton, key: const Key('save_for_later_button'), onTap: saveForLater),
          ],
        ]),
      );

  Widget _title(SumiPaper paper, String title, String note, {String? url}) => Row(children: [
        if (url != null) ...[SmartAlbumArt(artPath: '', artUrl: url, title: title, size: 60), const SizedBox(width: 14)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: sumiTitle(21, paper.text, height: 1.2)),
            const SizedBox(height: 3),
            Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: sumiText(16, paper.text2)),
          ]),
        ),
      ]);

  Widget _found(Widget title, List<Widget> middle, String label, Key key, VoidCallback? onTap) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          title,
          ...middle,
          const SizedBox(height: 14),
          GuideTarget(GuideTargetId.addLinkToPlaylist, child: SumiButton(label, key: key, filled: true, onTap: onTap)),
        ]),
      );

  Widget _track(AppLocalizations l10n, SumiPaper paper, RemoteTrack t) => _found(
        _title(paper, t.title, '${t.artist}, ${sumiTime(t.durationSeconds)}',
            url: t.thumbnailUrl.isEmpty ? null : t.thumbnailUrl),
        const [],
        l10n.importDownloadButton,
        const Key('download_track_button'),
        () => downloadTrack(t),
      );

  Widget _playlist(AppLocalizations l10n, SumiPaper paper, RemotePlaylist p) => _found(
        _title(paper, p.name, l10n.importVideosCount(p.entries.length)),
        const [],
        l10n.importDownloadCountButton(p.entries.length),
        const Key('download_playlist_button'),
        p.entries.isEmpty ? null : () => downloadPlaylist(p),
      );

  Widget _spotify(AppLocalizations l10n, SumiPaper paper, SpotifyAnalysisResult s, List<SpotifyMatch> matches) {
    final good = matches.where((m) => m.isAcceptable).length;
    final doubtful = matches.where((m) => m.isDoubtful).length;
    final art = s.thumbnailUrl ?? '';
    return _found(
      _title(paper, s.name, ['Spotify', ?s.subtitle].join(', '), url: art.isEmpty ? null : art),
      [
        if (s.isIncomplete)
          Padding(
            key: const Key('spotify_incomplete_notice'),
            padding: const EdgeInsets.only(top: 10),
            child: Text(l10n.importSpotifyIncomplete(s.itemsRead ?? s.tracks.length, s.expectedTotal!),
                style: sumiText(16, AppColors.warning, height: 1.35)),
          ),
        const SizedBox(height: 8),
        for (var i = 0; i < matches.length; i++)
          _Match(
            key: Key('spotify_match_row_$i'),
            match: matches[i],
            onTap: spotifyMatchIsReviewable(matches[i]) ? () => reviewSpotifyMatch(i) : null,
          ),
        const SizedBox(height: 8),
        Text(
          good == matches.length
              ? l10n.importSpotifyGoodMatchSummary(good, matches.length)
              : l10n.importSpotifyPartialMatchSummary(good, matches.length),
          style: sumiText(16, paper.text2),
        ),
        if (doubtful > 0)
          Text(l10n.importSpotifyDoubtfulHint(doubtful),
              key: const Key('spotify_doubtful_hint'), style: sumiText(16, AppColors.warning)),
      ],
      good == 0 ? l10n.importSpotifyNoMatchesButton : l10n.importDownloadCountButton(good),
      const Key('download_spotify_button'),
      good == 0 ? null : () => downloadSpotifyMatches(s, matches),
    );
  }
}

class _Match extends StatelessWidget {
  final SpotifyMatch match;
  final VoidCallback? onTap;
  const _Match({super.key, required this.match, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final paper = SumiLook.of(context).paper;
    final (label, color) = switch (spotifyRowStatus(match)) {
      SpotifyRowStatus.good => (l10n.importMatchGood(match.durationDiffSeconds!), AppColors.success),
      SpotifyRowStatus.review => (l10n.importMatchReview(match.durationDiffSeconds!), AppColors.caution),
      SpotifyRowStatus.doubtful => (l10n.importMatchDoubtful(match.durationDiffSeconds!), AppColors.warning),
      SpotifyRowStatus.discarded => (l10n.importMatchDiscarded, paper.text2),
      SpotifyRowStatus.none => (l10n.importMatchNone, AppColors.danger),
    };
    final found = match.youtubeTrack;
    return SumiTap(
      sink: false,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${match.original.title}, ${match.original.artist}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: sumiText(17, paper.text)),
              Text(found == null ? l10n.importMatchNoResult : '${found.title}, ${found.artist}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: sumiText(15, paper.text2)),
            ]),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(label, textAlign: TextAlign.end, style: sumiText(15, color, weight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}

class _Queue extends StatelessWidget {
  const _Queue();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final paper = SumiLook.of(context).paper;
    final downloads = context.watch<DownloadProvider>();
    final current = downloads.current;
    final waiting = downloads.queue.where((j) => j.queueId != current?.queueId).toList();
    final playlists = context.watch<MusicProvider>().playlists;
    String nameOf(String id) =>
        playlists.where((p) => p.id == id).firstOrNull?.name ?? l10n.importDeletedPlaylistFallback;
    const padding = EdgeInsets.fromLTRB(0, 18, 0, 4);
    Widget link(String label, VoidCallback onTap) => TextButton(onPressed: onTap, child: Text(label));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (current != null || waiting.isNotEmpty) ...[
        SumiSection(SumiStrings.onTheWay.of(context),
            padding: padding, trailing: link(l10n.importCancelAllButton, downloads.cancelAll)),
        if (current != null)
          DownloadProgressCard(
            title: current.displayTitle,
            subtitle: current.artist,
            phase: downloads.phase,
            progress: downloads.progress,
            queueRemaining: waiting.length,
            onCancel: () => downloads.cancelJob(current.queueId),
          ),
        for (final job in waiting.take(60))
          _Row(
            title: job.displayTitle,
            note: job.artist,
            action: SumiStrings.stop.of(context),
            onAction: () => downloads.cancelJob(job.queueId),
          ),
        if (waiting.length > 60)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(SumiStrings.andMore.of(context, {'n': waiting.length - 60}),
                style: sumiText(16, paper.text2)),
          ),
      ],
      if (downloads.failures.isNotEmpty) ...[
        SumiSection(SumiStrings.notArrived.of(context),
            padding: padding, trailing: link(l10n.importDismissButton, downloads.clearFailures)),
        for (final f in downloads.failures)
          _Row(
            title: f.title,
            note: [
              f.error != null ? localizedFriendlyError(l10n, f.error!).message : f.message,
              if (f.code != null) l10n.errorCodeLine(f.code!),
            ].join('\n'),
            noteColor: f.retryAfterSeconds != null ? AppColors.caution : AppColors.danger,
          ),
      ],
      if (downloads.pendingImports.isNotEmpty) ...[
        SumiSection(l10n.importWaitlistTitle,
            padding: padding, trailing: link(l10n.importRetryNowButton, downloads.retryPendingImports)),
        for (final p in downloads.pendingImports)
          _Row(
            title: p.sourceUrl,
            note: nameOf(p.playlistId),
            action: SumiStrings.remove.of(context),
            onAction: () => downloads.removePendingImport(p.id),
          ),
      ],
    ]);
  }
}

class _Row extends StatelessWidget {
  final String title, note;
  final Color? noteColor;
  final String? action;
  final VoidCallback? onAction;
  const _Row({required this.title, required this.note, this.noteColor, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    final paper = SumiLook.of(context).paper;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: sumiText(18, paper.text)),
              if (note.isNotEmpty) Text(note, style: sumiText(15, noteColor ?? paper.text2)),
            ]),
          ),
        ),
        if (action != null)
          SumiTool(SumiGlyph.cerrar, label: action!, size: 16, color: paper.text2, onTap: onAction),
      ]),
    );
  }
}
