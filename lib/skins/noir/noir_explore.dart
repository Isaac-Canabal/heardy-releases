import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/explore.dart';
import '../../models/guide.dart';
import '../../models/song.dart';
import '../../providers/explore_provider.dart';
import '../../screens/heardy_mixer_screen.dart';
import '../../screens/logic/explore_flow_mixin.dart';
import '../../screens/mixes_screen.dart';
import '../../services/download_source.dart';
import '../../services/explore_queue.dart';
import '../../services/remote_track_actions.dart';
import '../../services/stream_resolver.dart';
import '../../theme/app_theme.dart';
import '../../widgets/explore_shelves.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/remote_track_actions_mixin.dart';
import 'noir_art.dart';
import 'noir_icons.dart';
import 'noir_shell.dart';
import 'noir_strings.dart';
import 'noir_style.dart';
import 'noir_widgets.dart';

class NoirExplore extends StatefulWidget {
  final bool active;
  const NoirExplore({super.key, required this.active});

  @override
  State<NoirExplore> createState() => _NoirExploreState();
}

class _NoirExploreState extends State<NoirExplore>
    with RemoteTrackActionsMixin<NoirExplore>, WidgetsBindingObserver, ExploreFlowMixin<NoirExplore> {
  @override
  bool get exploreActive => widget.active;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final explore = watchExplore();
    return NoirBackdrop(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: refreshExplore,
          color: AppTheme.primaryLight,
          backgroundColor: const Color(0xFF191213),
          child: LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 620;
            return CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
              SliverToBoxAdapter(child: _header(context, l10n, wide)),
              SliverList.list(children: [
                if (explore.allHidden)
                  buildAllHidden(l10n)
                else
                  for (final id in explore.shelves) ?_shelf(id, explore.gate, l10n, wide),
                const SizedBox(height: 28),
              ]),
            ]);
          }),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, AppLocalizations l10n, bool wide) {
    final gutter = wide ? 32.0 : kNoirGutter;
    final title = NoirStrings.whatPlays.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(gutter, wide ? 26 : 22, gutter - 3, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: NoirHeadline(
                  wide ? title.replaceAll('\n', ' ') : title, NoirStrings.whatPlaysAccent.of(context))),
          NoirRound(NoirGlyph.refresh,
              key: const Key('explore_refresh_button'), label: l10n.exploreRefreshTooltip, onTap: refreshExplore),
          const SizedBox(width: 4),
          NoirRound(NoirGlyph.tune,
              key: const Key('explore_customize_button'), label: l10n.exploreCustomizeTooltip, onTap: openCustomize),
        ]),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(right: 3),
          child: GuideTarget(
            GuideTargetId.exploreSearch,
            child: NoirPress(
              key: const Key('explore_search_field'),
              onTap: openExploreSearch,
              label: l10n.exploreSearchHint,
              scale: false,
              radius: BorderRadius.circular(24),
              child: Container(
                constraints: const BoxConstraints(minHeight: 46),
                padding: const EdgeInsets.symmetric(horizontal: 15),
                decoration: BoxDecoration(
                    color: const Color(0xFF100B0C),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: NoirColors.line)),
                child: Row(children: [
                  const NoirIcon(NoirGlyph.search, size: 20, color: NoirColors.soft),
                  const SizedBox(width: 11),
                  Expanded(
                      child: Text(l10n.exploreSearchHint,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(14, color: NoirColors.soft))),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          GuideTarget(
            GuideTargetId.mixerButton,
            child: _Shortcut(
                key: const Key('explore_mixer_button'),
                glyph: NoirGlyph.mix,
                label: l10n.mixerTitle,
                onTap: () => Navigator.of(context).push(HeardyMixerScreen.route())),
          ),
          GuideTarget(
            GuideTargetId.mixesEntry,
            child: _Shortcut(
                key: const Key('explore_mixes_entry'),
                glyph: NoirGlyph.queue,
                label: NoirStrings.openMixes.of(context),
                onTap: () => Navigator.of(context).push(MixesScreen.route())),
          ),
        ]),
      ]),
    );
  }

  /// Tendencias, novedades y la radio con el aspecto de la maqueta; el resto,
  /// las estanterías compartidas con los colores del tema.
  Widget? _shelf(ExploreShelfId id, RemoteAccessGate gate, AppLocalizations l10n, bool wide) {
    if (gate != RemoteAccessGate.ok) return buildShelf(id, gate);
    final provider = context.read<ExploreProvider>();
    return switch (id) {
      ExploreShelfId.charts => ExploreShelfFrame<List<ExplorePlaylist>>(
          title: l10n.exploreChartsTitle,
          trailing: sectionMenu(id),
          state: provider.charts,
          onRetry: () => provider.reloadShelf(id),
          skeleton: const ExploreCardsSkeleton(size: 158),
          isEmpty: (l) => l.isEmpty,
          builder: (l) => _cards([
            for (final p in l) (p.title, p.subtitle, p.thumbnailUrl, p.playlistId, () => openRemotePlaylist(p)),
          ]),
        ),
      ExploreShelfId.newReleases => ExploreShelfFrame<List<ExploreAlbum>>(
          title: l10n.exploreNewReleasesTitle,
          trailing: sectionMenu(id),
          state: provider.newReleases,
          onRetry: () => provider.reloadShelf(id),
          skeleton: const ExploreCardsSkeleton(size: 158),
          isEmpty: (l) => l.isEmpty,
          builder: (l) => _cards([
            for (final a in l) (a.title, a.artist, a.thumbnailUrl, a.browseId, () => openRemoteAlbum(a)),
          ]),
        ),
      ExploreShelfId.radio => ExploreShelfFrame<List<RemoteTrack>>(
          title: l10n.exploreRadioTitle,
          trailing: sectionMenu(id),
          state: provider.radio,
          onRetry: () => provider.reloadShelf(id),
          skeleton: const ExploreCardsSkeleton(size: 120),
          isEmpty: (l) => l.isEmpty,
          builder: (l) => Padding(
            padding: EdgeInsets.symmetric(horizontal: wide ? 32 : kNoirGutter),
            child: Column(children: [for (var i = 0; i < l.length && i < 8; i++) _ranked(l, i)]),
          ),
        ),
      _ => buildShelf(id, gate),
    };
  }

  Widget _ranked(List<RemoteTrack> tracks, int i) {
    final track = tracks[i];
    return NoirRow(
      leading: Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
            width: 26,
            child: Text('${i + 1}',
                textScaler: TextScaler.noScaling, style: noirSerif(22, color: i < 3 ? AppTheme.primaryLight : NoirColors.soft))),
        NoirCover(url: track.thumbnailUrl, seed: track.id, size: 46, radius: 9),
      ]),
      title: track.title,
      subtitle: track.artist,
      onTap: streamingSupported
          ? () => playExploreTrack(track, queue: exploreQueueFrom(tracks, i))
          : () => downloadRemoteTrack(track),
      trailing: [
        if (streamingTrackId == track.id)
          const SizedBox.square(
              dimension: 44, child: Padding(padding: EdgeInsets.all(13), child: CircularProgressIndicator(strokeWidth: 2)))
        else
          NoirIconButton(NoirGlyph.download,
              size: 20, color: NoirColors.soft, label: l10nOf.searchListenDownloadAction, onTap: () => downloadRemoteTrack(track)),
      ],
    );
  }

  @override
  Widget buildRecent(AppLocalizations l10n, ExploreProvider provider) => ExploreShelfFrame<List<Song>>(
        title: l10n.exploreRecentTitle,
        trailing: sectionMenu(ExploreShelfId.recent),
        state: provider.recent,
        onRetry: provider.loadLocal,
        skeleton: const ExploreCardsSkeleton(size: 118),
        isEmpty: (songs) => songs.isEmpty,
        emptyState: ExploreEmptyNote(l10n.exploreRecentEmpty),
        builder: (songs) => _cards(size: 118, [
          for (final s in songs) (s.title, s.artist, '', s.id, () => playLocalSong(s, songs)),
        ], paths: [for (final s in songs) s.artPath]),
      );

  AppLocalizations get l10nOf => AppLocalizations.of(context)!;

  Widget _cards(List<(String, String, String, String, VoidCallback)> items, {double size = 158, List<String>? paths}) => ExploreHorizontalList(
        height: size + 14 + MediaQuery.textScalerOf(context).scale(27) * 1.4,
        itemCount: items.length,
        itemBuilder: (_, i) {
          final (title, subtitle, url, seed, open) = items[i];
          return NoirPress(
            onTap: open,
            label: '$title, $subtitle',
            child: SizedBox(
              width: size,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NoirCover(path: paths?[i], url: url, seed: seed, size: size, radius: 14),
                const SizedBox(height: 9),
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(14.5, weight: FontWeight.w500)),
                Text(subtitle,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(12.5, color: NoirColors.faint)),
              ]),
            ),
          );
        },
      );
}

class _Shortcut extends StatelessWidget {
  final NoirGlyph glyph;
  final String label;
  final VoidCallback onTap;
  const _Shortcut({super.key, required this.glyph, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => NoirPress(
        onTap: onTap,
        label: label,
        radius: BorderRadius.circular(18),
        child: SizedBox(
          height: 46,
          child: Center(
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                  color: const Color(0xFF120C0D),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: NoirColors.line)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                NoirIcon(glyph, size: 18, color: AppTheme.primaryLight),
                const SizedBox(width: 8),
                Text(label, style: noirSans(13, weight: FontWeight.w500)),
              ]),
            ),
          ),
        ),
      );
}
