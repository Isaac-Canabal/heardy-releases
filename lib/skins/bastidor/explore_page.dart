import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/explore_provider.dart';
import '../../screens/heardy_mixer_screen.dart';
import '../../screens/logic/explore_flow_mixin.dart';
import '../../screens/mixes_screen.dart';
import '../../services/download_source.dart';
import '../../services/remote_track_actions.dart';
import '../../services/stream_resolver.dart';
import '../../widgets/explore_customize_sheet.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/remote_track_actions_mixin.dart';
import '../skin_page.dart';
import 'bastidor_strings.dart';
import 'folder_page.dart';
import 'rack_kit.dart';
import 'rack_look.dart';
import 'rack_now.dart';

/// Explorar como una radio: cada estantería es una emisora y se ve una cada vez.
class ExplorePage extends StatefulWidget {
  final bool active;
  const ExplorePage({super.key, required this.active});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage>
    with RemoteTrackActionsMixin<ExplorePage>, WidgetsBindingObserver, ExploreFlowMixin<ExplorePage> {
  @override
  bool get exploreActive => widget.active;

  ExploreShelfId? _station;

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    final explore = watchExplore();
    final shell = SkinShellScope.maybeOf(context);
    final stations = explore.shelves;
    final station = stations.contains(_station) ? _station : stations.firstOrNull;
    return SafeArea(
      bottom: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RackHeader(
          title: l10n.exploreTitle,
          leading: shell == null || shell.isDesktop ? null : RackBack(onPressed: () => shell.selectPage(SkinPage.add)),
          actions: [
            RackKey(
              key: const Key('explore_customize_button'),
              icon: Icons.tune_sharp,
              tooltip: l10n.exploreCustomizeTooltip,
              padding: EdgeInsets.zero,
              onPressed: openCustomize,
            ),
            RackKey(
              key: const Key('explore_refresh_button'),
              icon: Icons.refresh_sharp,
              tooltip: l10n.exploreRefreshTooltip,
              padding: EdgeInsets.zero,
              onPressed: refreshExplore,
            ),
          ],
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: refreshExplore,
            child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: look.margin),
                sliver: SliverToBoxAdapter(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _search(look, l10n),
                    SizedBox(height: look.gap),
                    Row(children: [
                      Expanded(
                        child: GuideTarget(
                          GuideTargetId.mixerButton,
                          child: RackKey(
                            key: const Key('explore_mixer_button'),
                            icon: Icons.graphic_eq_sharp,
                            label: l10n.mixerTitle,
                            onPressed: () => Navigator.of(context).push(HeardyMixerScreen.route()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: GuideTarget(
                          GuideTargetId.mixesEntry,
                          child: RackKey(
                            key: const Key('explore_mixes_entry'),
                            icon: Icons.queue_music_sharp,
                            label: BastidorStrings.mixes.of(context),
                            onPressed: () => Navigator.of(context).push(MixesScreen.route()),
                          ),
                        ),
                      ),
                    ]),
                    SizedBox(height: look.gap),
                    if (station != null)
                      Tuner(
                        stations: [for (final s in stations) exploreShelfLabel(l10n, s)],
                        index: stations.indexOf(station),
                        onSelected: (i) => setState(() => _station = stations[i]),
                      ),
                  ]),
                ),
              ),
              if (explore.allHidden)
                SliverToBoxAdapter(child: buildAllHidden(l10n))
              else if (station != null)
                ..._content(look, l10n, station, explore.gate),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _search(RackLook look, AppLocalizations l10n) {
    final p = look.paint;
    return GuideTarget(
      GuideTargetId.exploreSearch,
      child: RackPanel(
        sheet: RackSheet.well,
        child: Semantics(
          button: true,
          child: InkWell(
            key: const Key('explore_search_field'),
            onTap: openExploreSearch,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 50),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(children: [
                  Icon(Icons.search_sharp, color: p.wellInk2),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(l10n.exploreSearchHint,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.body(p.wellInk2, size: 16)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// La emisora de recomendaciones es una lista propia; las demás conservan sus
  /// tarjetas.
  List<Widget> _content(RackLook look, AppLocalizations l10n, ExploreShelfId station, RemoteAccessGate gate) {
    final radio = context.read<ExploreProvider>().radio;
    final tracks = radio.data ?? const <RemoteTrack>[];
    if (station == ExploreShelfId.radio && gate == RemoteAccessGate.ok && tracks.isNotEmpty) {
      return [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(look.margin, look.gap, look.margin, 0),
          sliver: SliverList.builder(
            itemCount: tracks.length,
            itemBuilder: (context, i) => RemoteRow(
              track: tracks[i],
              loading: streamingTrackId == tracks[i].id,
              onListen: streamingSupported ? () => playExploreTrack(tracks[i], queue: tracks.sublist(i)) : null,
              onDownload: () => downloadRemoteTrack(tracks[i]),
            ),
          ),
        ),
      ];
    }
    final shelf = buildShelf(station, gate);
    return [
      SliverToBoxAdapter(
        child: shelf ??
            Padding(
              padding: EdgeInsets.fromLTRB(look.margin, look.gap, look.margin, 0),
              child: RackNotice(icon: Icons.radio_sharp, title: BastidorStrings.stationEmpty.of(context)),
            ),
      ),
    ];
  }
}

/// Una canción de fuera de la biblioteca, con escuchar y descargar.
class RemoteRow extends StatelessWidget {
  final RemoteTrack track;
  final bool loading;
  final VoidCallback? onListen;
  final VoidCallback onDownload;
  const RemoteRow(
      {super.key, required this.track, required this.loading, required this.onListen, required this.onDownload});

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: EdgeInsets.only(bottom: look.gap / 2),
      child: SongRow(
        title: track.title,
        artist: track.durationSeconds > 0 ? '${track.artist}, ${clockOf(track.durationSeconds)}' : track.artist,
        seconds: 0,
        coverUrl: track.thumbnailUrl,
        onTap: loading ? null : (onListen ?? onDownload),
        trailing: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (onListen != null) ...[
              RackKey(
                key: Key('stream_track_button_${track.id}'),
                icon: Icons.play_arrow_sharp,
                tooltip: '${l10n.searchListenTooltip}: ${track.title}',
                padding: EdgeInsets.zero,
                face: loading
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : null,
                onPressed: loading ? null : onListen,
              ),
              const SizedBox(width: 6),
            ],
            RackKey(
              key: Key('download_track_button_${track.id}'),
              icon: Icons.download_sharp,
              tooltip: '${l10n.searchListenDownloadAction}: ${track.title}',
              padding: EdgeInsets.zero,
              onPressed: onDownload,
            ),
          ]),
        ),
      ),
    );
  }
}

/// El dial de emisoras: se desliza, se toca un nombre o se usan las flechas.
class Tuner extends StatefulWidget {
  final List<String> stations;
  final int index;
  final ValueChanged<int> onSelected;
  const Tuner({super.key, required this.stations, required this.index, required this.onSelected});

  @override
  State<Tuner> createState() => _TunerState();
}

class _TunerState extends State<Tuner> {
  static const _step = 228.0;
  late final _scroll = ScrollController(initialScrollOffset: widget.index * _step);

  @override
  void didUpdateWidget(Tuner old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index || old.stations.length != widget.stations.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _settle());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _settle() {
    if (!mounted || !_scroll.hasClients) return;
    final to = widget.index * _step;
    if ((_scroll.offset - to).abs() < 1) return;
    MediaQuery.disableAnimationsOf(context)
        ? _scroll.jumpTo(to)
        : _scroll.animateTo(to, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final last = widget.stations.length - 1;
    return RackPanel(
      child: Column(children: [
        ColoredBox(
          color: p.well,
          child: SizedBox(
            height: MediaQuery.textScalerOf(context).scale(18) + 52,
            child: LayoutBuilder(builder: (context, box) {
              final side = (box.maxWidth - _step) / 2;
              return Stack(children: [
                NotificationListener<ScrollEndNotification>(
                  onNotification: (end) {
                    final at = (_scroll.offset / _step).round().clamp(0, last);
                    if (at != widget.index) {
                      widget.onSelected(at);
                    } else {
                      WidgetsBinding.instance.addPostFrameCallback((_) => _settle());
                    }
                    return true;
                  },
                  child: SingleChildScrollView(
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: side.clamp(0, double.infinity)),
                    child: CustomPaint(
                      painter: TunerTicks(p.well, p.wellInk2, null),
                      child: Row(children: [
                        for (final (i, name) in widget.stations.indexed)
                          Semantics(
                            button: true,
                            selected: i == widget.index,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => widget.onSelected(i),
                              child: SizedBox(
                                width: _step,
                                child: Align(
                                  alignment: const Alignment(0, -.55),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                    child: Text(name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: RackType.row(i == widget.index ? p.wellInk : p.wellInk2, size: 17)),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(width: 4, height: 30, color: p.lamp),
                ),
              ]);
            }),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            RackKey(
              key: const Key('bastidor_station_previous'),
              icon: Icons.arrow_back_sharp,
              tooltip: BastidorStrings.stationPrevious.of(context),
              onPressed: widget.index > 0 ? () => widget.onSelected(widget.index - 1) : null,
            ),
            Text('${widget.index + 1} / ${last + 1}', style: RackType.digits(p.ink2)),
            RackKey(
              key: const Key('bastidor_station_next'),
              icon: Icons.arrow_forward_sharp,
              tooltip: BastidorStrings.stationNext.of(context),
              onPressed: widget.index < last ? () => widget.onSelected(widget.index + 1) : null,
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Las marcas de la banda; con [needle], también la aguja en el centro.
class TunerTicks extends CustomPainter {
  final Color well, tick;
  final Color? needle;
  const TunerTicks(this.well, this.tick, this.needle);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = well);
    final paint = Paint()
      ..color = tick
      ..strokeWidth = 1.5;
    for (var x = 9.5; x < size.width; x += 19) {
      canvas.drawLine(Offset(x, size.height - 20), Offset(x, size.height), paint);
    }
    if (needle != null) {
      canvas.drawRect(Rect.fromLTWH(size.width / 2 - 2, size.height - 28, 4, 28), Paint()..color = needle!);
    }
  }

  @override
  bool shouldRepaint(TunerTicks old) => old.well != well || old.tick != tick || old.needle != needle;
}
