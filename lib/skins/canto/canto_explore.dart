import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/song.dart';
import '../../providers/explore_provider.dart';
import '../../screens/heardy_mixer_screen.dart';
import '../../screens/logic/explore_flow_mixin.dart';
import '../../screens/mixes_screen.dart';
import '../../services/download_source.dart';
import '../../services/explore_logic.dart';
import '../../services/explore_queue.dart';
import '../../services/stream_resolver.dart';
import '../../widgets/explore_shelves.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/remote_track_actions_mixin.dart';

import '../skin_page.dart';
import 'canto_gaps.dart';
import 'canto_logic.dart';
import 'canto_options.dart';
import 'canto_shelf.dart';
import 'canto_strings.dart';
import 'canto_widgets.dart';

/// Explorar como la tienda: lo tuyo de canto, lo nuevo de frente.
class CantoExplore extends StatefulWidget {
  final bool active;
  const CantoExplore({super.key, required this.active});

  @override
  State<CantoExplore> createState() => _CantoExploreState();
}

class _CantoExploreState extends State<CantoExplore> with RemoteTrackActionsMixin<CantoExplore>, WidgetsBindingObserver, ExploreFlowMixin<CantoExplore> {
  @override
  bool get exploreActive => widget.active;

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    final explore = watchExplore();
    final shell = SkinShellScope.maybeOf(context);
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: refreshExplore,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            CantoHeader(
              CantoStrings.explore.of(context),
              onBack: shell == null || shell.isDesktop ? null : () => shell.selectPage(SkinPage.home),
              actions: [
                GuideTarget(
                  GuideTargetId.mixerButton,
                  child: IconButton(
                    key: const Key('explore_mixer_button'),
                    tooltip: l10n.mixerTitle,
                    icon: Icon(Icons.multitrack_audio_rounded, color: look.ink),
                    onPressed: () => Navigator.of(context).push(HeardyMixerScreen.route()),
                  ),
                ),
                IconButton(
                  key: const Key('explore_customize_button'),
                  tooltip: l10n.exploreCustomizeTooltip,
                  icon: Icon(Icons.tune_rounded, color: look.ink),
                  onPressed: openCustomize,
                ),
                IconButton(
                  key: const Key('explore_refresh_button'),
                  tooltip: l10n.exploreRefreshTooltip,
                  icon: Icon(Icons.refresh_rounded, color: look.ink),
                  onPressed: refreshExplore,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(kCantoGutter, 8, kCantoGutter, 0),
              child: GuideTarget(
                GuideTargetId.exploreSearch,
                child: Material(
                  color: look.paper,
                  shape: Border.all(color: look.line),
                  child: InkWell(
                    key: const Key('explore_search_field'),
                    onTap: openExploreSearch,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 54),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Row(children: [
                        Icon(Icons.search_rounded, color: look.ink),
                        const SizedBox(width: 12),
                        Expanded(child: Text(l10n.exploreSearchHint, style: TextStyle(color: look.ink2, fontSize: 16))),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
            GuideTarget(
              GuideTargetId.mixesEntry,
              child: InkWell(
                key: const Key('explore_mixes_entry'),
                onTap: () => Navigator.of(context).push(MixesScreen.route()),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 60),
                  padding: const EdgeInsets.symmetric(horizontal: kCantoGutter, vertical: 8),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(l10n.mixesTitle, style: TextStyle(color: look.ink, fontSize: 16, fontWeight: FontWeight.w700)),
                        Text(l10n.mixesEntrySubtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink2, fontSize: 13)),
                      ]),
                    ),
                    Icon(Icons.chevron_right_rounded, color: look.ink),
                  ]),
                ),
              ),
            ),
            if (explore.allHidden) buildAllHidden(l10n) else for (final id in explore.shelves) ?buildShelf(id, explore.gate),
          ],
        ),
      ),
    );
  }

  /// «Escuchar de nuevo» son canciones tuyas: van de canto, en su estante.
  @override
  Widget buildRecent(AppLocalizations l10n, ExploreProvider provider) {
    final look = CantoLook.of(context);
    final metrics = SpineMetrics(look, const {});
    return ExploreShelfFrame<List<Song>>(
      title: l10n.exploreRecentTitle,
      trailing: sectionMenu(ExploreShelfId.recent),
      state: provider.recent,
      onRetry: provider.loadLocal,
      skeleton: SizedBox(height: CantoShelfRow.heightOf(metrics)),
      isEmpty: (songs) => songs.isEmpty,
      emptyState: ExploreEmptyNote(l10n.exploreRecentEmpty),
      builder: (songs) => CantoNow(
        builder: (context, now) => CantoShelfRow(
          items: [for (final s in songs) SpineItem.of(s)],
          metrics: metrics,
          shelfId: 'recientes',
          playingId: now?.id,
          onPlay: (s) => playLocalSong(s.song!, songs),
        ),
      ),
    );
  }

  /// Las canciones de fuera, de frente sobre su tabla.
  @override
  Widget tracksRow(List<RemoteTrack> tracks, {bool upscale = false}) {
    final look = CantoLook.of(context);
    const size = 148.0;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return SizedBox(
      height: size + 6 + 66 * scale + 12,
      child: Stack(
        children: [
          Positioned(left: 0, right: 0, top: size, height: 6, child: ColoredBox(color: look.calm ? look.line : look.wall.board)),
          ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: kCantoGutter),
            itemExtent: size + 10,
            itemCount: tracks.length,
            itemBuilder: (context, i) {
              final t = upscale ? withUpscaledThumbnail(tracks[i]) : tracks[i];
              void play() => playExploreTrack(t, queue: exploreQueueFrom(tracks, i, transform: upscale ? withUpscaledThumbnail : null));
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      button: true,
                      label: '${t.title}, ${t.artist}',
                      excludeSemantics: true,
                      child: GestureDetector(
                        onTap: streamingSupported ? play : () => downloadRemoteTrack(t),
                        child: Stack(alignment: Alignment.center, children: [
                          CantoCover.item(spineOfTrack(t), size: size, look: look),
                          if (streamingTrackId == t.id) SizedBox.square(dimension: 34, child: CircularProgressIndicator(color: look.pop)),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(spineTitleOf(t.title, t.artist),
                                  maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink, fontSize: 14, height: 1.15, fontWeight: FontWeight.w700)),
                              Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink2, fontSize: 12)),
                            ]),
                          ),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
                            tooltip: CantoStrings.bring.of(context),
                            icon: Icon(Icons.add_rounded, color: look.ink),
                            onPressed: () => downloadRemoteTrack(t),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
