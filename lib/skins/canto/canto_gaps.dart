import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/song.dart';
import '../../providers/explore_provider.dart';
import '../../screens/logic/explore_flow_mixin.dart';
import '../../services/database_helper.dart';
import '../../services/download_source.dart';
import '../../services/stream_resolver.dart';
import '../../widgets/remote_track_actions_mixin.dart';
import 'canto_lettering.dart';
import 'canto_logic.dart';
import 'canto_options.dart';
import 'canto_spine.dart';
import 'canto_strings.dart';
import 'canto_widgets.dart';

typedef CantoGap = ({RemoteTrack track, SpineItem left, SpineItem right});

SpineItem spineOfTrack(RemoteTrack t) =>
    SpineItem(id: t.id, title: t.title, artist: t.artist, seconds: t.durationSeconds, artUrl: t.thumbnailUrl);

/// Coloca cada sugerencia entre dos canciones de la biblioteca: junto a una del
/// mismo artista si la hay; si no, junto a la de duración más parecida.
List<CantoGap> gapsFor(List<RemoteTrack> tracks, List<Song> library, {int limit = 12}) {
  if (library.length < 2) return const [];
  String key(String s) => s.trim().toLowerCase();
  final byArtist = <String, List<Song>>{};
  for (final s in library) {
    byArtist.putIfAbsent(key(s.artist), () => []).add(s);
  }
  final byLength = [...library]..sort((a, b) => a.duration != b.duration ? a.duration.compareTo(b.duration) : a.id.compareTo(b.id));
  final owned = {for (final s in library) '${key(spineTitleOf(s.title, s.artist))}|${key(s.artist)}'};
  final urls = {for (final s in library) ?s.sourceUrl};
  final seen = <String>{};
  final out = <CantoGap>[];
  for (final t in tracks) {
    if (out.length >= limit) break;
    if (!seen.add(t.id) || urls.contains(t.sourceUrl) || owned.contains('${key(spineTitleOf(t.title, t.artist))}|${key(t.artist)}')) continue;
    var near = 0;
    for (var i = 1; i < byLength.length; i++) {
      if ((byLength[i].duration - t.durationSeconds).abs() < (byLength[near].duration - t.durationSeconds).abs()) near = i;
    }
    // Varias sugerencias de duración parecida no caen siempre en el mismo hueco.
    near = (near + out.length) % byLength.length;
    final same = byArtist[key(t.artist)];
    final left = same == null ? byLength[near] : same[stableHash(t.id) % same.length];
    var right = byLength[(near + 1) % byLength.length];
    if (right.id == left.id) right = byLength[(near + 2) % byLength.length];
    if (right.id == left.id) right = byLength[near];
    out.add((track: t, left: SpineItem.of(left), right: SpineItem.of(right)));
  }
  return out;
}

/// «Huecos en tus estantes»: las sugerencias de Explorar, de una en una.
class CantoGaps extends StatefulWidget {
  final bool active;
  const CantoGaps({super.key, required this.active});

  @override
  State<CantoGaps> createState() => _CantoGapsState();
}

class _CantoGapsState extends State<CantoGaps> with RemoteTrackActionsMixin<CantoGaps>, WidgetsBindingObserver, ExploreFlowMixin<CantoGaps> {
  List<Song> _library = const [];
  final _scroll = ScrollController();
  bool _wasActive = false;

  @override
  bool get exploreActive => widget.active;

  @override
  void initState() {
    super.initState();
    _wasActive = widget.active;
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(CantoGaps old) {
    super.didUpdateWidget(old);
    if (widget.active && !_wasActive) _load();
    _wasActive = widget.active;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final songs = await DatabaseHelper.instance.getSongs();
    if (mounted) setState(() => _library = [for (final s in songs) if (!s.missing) s]);
  }

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    watchExplore();
    final explore = context.read<ExploreProvider>();
    final gaps = gapsFor([
      ...?explore.radio.data,
      for (final s in explore.home.data ?? const []) ...s.tracks,
    ], _library);
    if (gaps.isEmpty) return const SizedBox.shrink();
    final metrics = SpineMetrics(look, const {});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 26),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kCantoGutter),
          child: Text(CantoStrings.gaps.of(context), style: CantoLettering.heading(look, 20)),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
          final page = math.min(box.maxWidth - 34, 380.0);
          final art = math.min(page - 116, 232.0);
          return SizedBox(
            height: art + 6 + 84 * scale,
            child: ListView.builder(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              physics: _Snap(page),
              padding: const EdgeInsets.only(left: kCantoGutter - 8, right: 24),
              itemExtent: page,
              itemCount: gaps.length,
              itemBuilder: (context, i) => _gap(look, metrics, gaps[i], art, gaps),
            ),
          );
        }),
      ],
    );
  }

  Widget _gap(CantoLook look, SpineMetrics metrics, CantoGap gap, double art, List<CantoGap> all) {
    final t = gap.track;
    final playable = streamingSupported;
    void listen() => playExploreTrack(t, queue: [for (final g in all.skipWhile((g) => g.track.id != t.id)) g.track]);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: art,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ExcludeSemantics(child: CantoSpine(item: gap.left, metrics: metrics, width: 40, height: art * .88, shelfId: 'gap')),
                const SizedBox(width: 8),
                Semantics(
                  button: playable,
                  label: '${CantoStrings.listen.of(context)}: ${t.title}',
                  excludeSemantics: true,
                  child: GestureDetector(onTap: playable ? listen : null, child: CantoCover.item(spineOfTrack(t), size: art, look: look)),
                ),
                const SizedBox(width: 8),
                ExcludeSemantics(child: CantoSpine(item: gap.right, metrics: metrics, width: 40, height: art * .88, shelfId: 'gap')),
              ],
            ),
          ),
          Container(height: 6, color: look.calm ? look.line : look.wall.board),
          Expanded(
            child: Row(
              children: [
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(spineTitleOf(t.title, t.artist),
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink, fontSize: 16, height: 1.15, fontWeight: FontWeight.w700)),
                      Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink2, fontSize: 13)),
                    ],
                  ),
                ),
                if (playable)
                  IconButton(
                    tooltip: CantoStrings.listen.of(context),
                    icon: streamingTrackId == t.id
                        ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: look.ink))
                        : Icon(Icons.hearing_rounded, color: look.ink),
                    onPressed: listen,
                  ),
                CantoButton(CantoStrings.bring.of(context), onTap: () => downloadRemoteTrack(t)),
                const SizedBox(width: 6),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Encaja en cada hueco aunque la página sea más estrecha que la pantalla.
class _Snap extends ScrollPhysics {
  final double page;
  const _Snap(this.page, {super.parent});

  @override
  _Snap applyTo(ScrollPhysics? ancestor) => _Snap(page, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if ((velocity <= 0 && position.pixels <= position.minScrollExtent) || (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final at = position.pixels / page;
    final to = velocity > 120 ? at.floor() + 1 : (velocity < -120 ? at.ceil() - 1 : at.round());
    final target = (to * page).clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - position.pixels).abs() < toleranceFor(position).distance) return null;
    return ScrollSpringSimulation(spring, position.pixels, target, velocity, tolerance: toleranceFor(position));
  }

  @override
  bool get allowImplicitScrolling => false;
}
