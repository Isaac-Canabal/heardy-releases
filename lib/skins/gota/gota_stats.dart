import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/period_statistics_controller.dart';
import '../../providers/sync_provider.dart';
import '../../services/period_statistics.dart';
import '../../services/statistics_labels.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/mini_player.dart';
import 'gota_character.dart';
import 'gota_icons.dart';
import 'gota_palette.dart';
import 'gota_path.dart';
import 'gota_playlist.dart' show gotaLongTime;
import 'gota_strings.dart';
import 'gota_widgets.dart';

/// Cada cuánto va una guía del gráfico: la primera medida redonda que deja como
/// mucho tres.
int gotaGuideStep(int maxSeconds) => const [60, 300, 900, 1800, 3600, 7200, 14400]
    .firstWhere((step) => maxSeconds / step < 3.2, orElse: () => (maxSeconds / 3 / 3600).ceil() * 3600);

class GotaStatistics extends StatefulWidget {
  /// Como ruta suelta: con botón de volver y mini reproductor.
  final bool route;
  final PeriodStatisticsController? controller;
  const GotaStatistics({super.key, this.route = false, this.controller});

  @override
  State<GotaStatistics> createState() => _GotaStatisticsState();
}

class _GotaStatisticsState extends State<GotaStatistics> {
  late final _controller = widget.controller ?? PeriodStatisticsController();
  SyncProvider? _sync;
  int _revision = 0;
  int? _hour;
  bool _artists = false;
  bool _wasActive = true;

  @override
  void initState() {
    super.initState();
    _controller.load();
    _sync = context.read<SyncProvider?>()?..addListener(_onSync);
    _revision = _sync?.historyRevision ?? 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // La sección vive montada: al volver a ella se ponen al día los minutos.
    final active = TickerMode.valuesOf(context).enabled;
    if (active && !_wasActive) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _controller.load() : null);
    _wasActive = active;
  }

  void _onSync() {
    if (_sync!.historyRevision == _revision) return;
    _revision = _sync!.historyRevision;
    _controller.load();
  }

  @override
  void dispose() {
    _sync?.removeListener(_onSync);
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  void _move(Future<void> Function() change) {
    _hour = null;
    change();
  }

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final body = GotaStatusBar(
      onDark: tones.zoneIsDark,
      child: GuideTarget(
        GuideTargetId.statistics,
        child: ListenableBuilder(listenable: _controller, builder: (context, _) => _content(context, tones)),
      ),
    );
    if (!widget.route) return body;
    return Scaffold(
      backgroundColor: tones.paper,
      body: Column(children: [
        Expanded(child: body),
        MediaQuery.removePadding(context: context, removeTop: true, child: const MiniPlayer()),
      ]),
    );
  }

  Widget _content(BuildContext context, GotaTones tones) {
    final l10n = AppLocalizations.of(context)!;
    final data = _controller.data;
    // Los datos anteriores siguen a la vista mientras llegan los nuevos, salvo
    // que sean de otro tipo de periodo: el gráfico no casaría con el selector.
    final ready = data != null && data.period == _controller.period ? data : null;
    final month = _controller.period == StatsPeriod.month;
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        ColoredBox(
          color: tones.zone,
          child: SafeArea(
            bottom: false,
            child: _Centered(child: _header(context, tones, l10n, ready)),
          ),
        ),
        if (ready == null)
          SizedBox(
            height: 260,
            child: Center(
              child: _controller.failed
                  ? GotaPill(l10n.exploreShelfRetry, icon: GotaIcons.refresh, onTap: _controller.load)
                  : CircularProgressIndicator(color: tones.mark),
            ),
          )
        else if (ready.isEmpty) ...[
          _Edge(tones),
          GotaEmpty(
            key: const Key('statistics_empty'),
            title: GotaStrings.nothingPlayed.of(context),
            body: _controller.isCurrent ? l10n.statsEmptyHint : null,
            action: _controller.isCurrent
                ? null
                : GotaPill(GotaStrings.backToToday.of(context), onTap: () => _move(() async {
                      while (_controller.canGoNext) {
                        await _controller.next();
                      }
                    })),
          ),
        ] else ...[
          if (month) ...[
            _Edge(tones),
            _Centered(child: _Calendar(controller: _controller, data: ready)),
          ] else
            _Drips(controller: _controller, data: ready),
          LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 760;
            final clock = _controller.period == StatsPeriod.day ? null : _clock(context, tones, l10n, ready);
            final top = _top(context, tones, l10n, ready);
            final streak = ready.streakDays > 1 ? _streak(context, tones, ready.streakDays) : null;
            if (!wide) {
              return Column(children: [if (clock != null) clock, top, if (streak != null) streak]);
            }
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (clock != null || streak != null)
                      Expanded(child: Column(children: [if (clock != null) clock, if (streak != null) streak])),
                    Expanded(child: top),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _header(BuildContext context, GotaTones tones, AppLocalizations l10n, PeriodStatistics? data) {
    final change = data == null || data.isEmpty ? null : statsChangeLabel(l10n, data);
    final chart = _controller.period != StatsPeriod.month;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Row(
            children: [
              if (widget.route) ...[
                GotaRound(GotaIcons.back,
                    key: const Key('statistics_back'),
                    color: tones.onZone,
                    label: GotaStrings.back.of(context),
                    onTap: () => Navigator.of(context).maybePop()),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: GotaSegments<StatsPeriod>(
                  options: {
                    StatsPeriod.day: l10n.statsDay,
                    StatsPeriod.week: l10n.statsWeek,
                    StatsPeriod.month: l10n.statsMonth,
                  },
                  value: _controller.period,
                  color: tones.onZone,
                  keyOf: (p) => Key('statistics_period_${p.name}'),
                  onChanged: (p) => _move(() => _controller.setPeriod(p)),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  statsPeriodTitle(l10n, _controller.period, _controller.periodStart, now: _controller.now),
                  key: const Key('statistics_period_title'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GotaType.heading(21, tones.onZone),
                ),
              ),
              GotaRound(GotaIcons.back,
                  key: const Key('statistics_previous'),
                  color: tones.onZone,
                  label: l10n.statsPrevious,
                  onTap: () => _move(_controller.previous)),
              const SizedBox(width: 8),
              GotaRound(GotaIcons.forward,
                  key: const Key('statistics_next'),
                  color: tones.onZone,
                  label: l10n.statsNext,
                  onTap: _controller.canGoNext ? () => _move(_controller.next) : null),
            ],
          ),
        ),
        if (data != null && !data.isEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
            child: _Total(data.totalSeconds, color: tones.onZone),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 26),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
              child: Text(change ?? '', style: GotaType.text(16, tones.onZoneMuted)),
            ),
          ),
        ],
        SizedBox(height: chart && data != null && !data.isEmpty ? 14 : 22),
      ],
    );
  }

  Widget _clock(BuildContext context, GotaTones tones, AppLocalizations l10n, PeriodStatistics data) {
    final hour = _hour ?? data.favouriteHour ?? 0;
    return Padding(
      padding: const EdgeInsets.only(top: 34),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(l10n.statsClockTitle, style: GotaType.heading(21, tones.text)),
          ),
          const SizedBox(height: 10),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: AspectRatio(
                aspectRatio: 344 / 300,
                child: LayoutBuilder(builder: (context, box) {
                  void pick(Offset at) {
                    final dx = at.dx - box.maxWidth / 2, dy = at.dy - box.maxHeight / 2;
                    setState(() => _hour = (math.atan2(dx, -dy) / math.pi * 12 % 24).floor());
                  }

                  return _Adjustable(
                    label: GotaStrings.hourPicker.of(context),
                    value: '${statsHourLabel(hour)}, ${gotaLongTime(data.hourSeconds[hour])}',
                    onStep: (d) => setState(() => _hour = (hour + d) % 24),
                    child: GestureDetector(
                      excludeFromSemantics: true,
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => pick(d.localPosition),
                      onHorizontalDragUpdate: (d) => pick(d.localPosition),
                      child: CustomPaint(
                        size: box.biggest,
                        painter: _ClockPainter(data.hourSeconds, hour, tones, MediaQuery.textScalerOf(context)),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _top(BuildContext context, GotaTones tones, AppLocalizations l10n, PeriodStatistics data) {
    return Padding(
      padding: const EdgeInsets.only(top: 34),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(GotaStrings.mostPlayed.of(context), style: GotaType.heading(21, tones.text)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: GotaSegments<bool>(
              options: {false: GotaStrings.songs.of(context), true: GotaStrings.artists.of(context)},
              value: _artists,
              onChanged: (v) => setState(() => _artists = v),
            ),
          ),
          if (_artists)
            for (final (i, artist) in data.topArtists.indexed)
              GotaRow(
                leading: SizedBox(
                  width: 40,
                  child: Text('${i + 1}', textAlign: TextAlign.center, style: GotaType.title(22, tones.text)),
                ),
                title: artist.name,
                time: gotaLongTime(artist.seconds),
              )
          else
            for (final song in data.topSongs)
              GotaRow(
                leading: GotaCover(seed: song.id, artPath: song.artPath, size: 48),
                title: song.title,
                subtitle: song.artist,
                time: gotaLongTime(song.seconds),
              ),
        ],
      ),
    );
  }

  Widget _streak(BuildContext context, GotaTones tones, int days) => Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Center(
          child: MergeSemantics(
            child: Semantics(
              label: '$days',
              child: Column(
                children: [
                  if (tones.character)
                    GotaCharacter(GotaPose.streak, width: 150, number: days)
                  else
                    ExcludeSemantics(child: Text('$days', style: GotaType.title(64, tones.text))),
                  const SizedBox(height: 4),
                  Text(GotaStrings.streakText.of(context), style: GotaType.strong(17, tones.text)),
                ],
              ),
            ),
          ),
        ),
      );
}

class _Centered extends StatelessWidget {
  const _Centered({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: child));
}

class _Edge extends StatelessWidget {
  const _Edge(this.tones);
  final GotaTones tones;
  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: _edgeColor(tones), child: const SizedBox(height: 10, width: double.infinity));
}

Color _edgeColor(GotaTones tones) =>
    tones.zoneIsDark && !tones.isNight ? tones.zone : tones.ink;

/// El total, con las cifras mucho más grandes que las unidades.
class _Total extends StatelessWidget {
  const _Total(this.seconds, {required this.color});
  final int seconds;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = gotaLongTime(seconds);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        key: const Key('statistics_total'),
        TextSpan(children: [
          for (final part in text.split(' '))
            TextSpan(
              text: '$part${int.tryParse(part) == null ? '  ' : ' '}',
              style: int.tryParse(part) == null ? GotaType.heading(26, color) : GotaType.title(58, color),
            ),
        ]),
      ),
    );
  }
}

/// Gráfico que se recorre con las flechas o con acciones de accesibilidad.
class _Adjustable extends StatefulWidget {
  const _Adjustable({required this.label, required this.value, required this.onStep, required this.child});
  final String label;
  final String value;
  final ValueChanged<int> onStep;
  final Widget child;

  @override
  State<_Adjustable> createState() => _AdjustableState();
}

class _AdjustableState extends State<_Adjustable> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    return Focus(
      onFocusChange: (v) => setState(() => _focused = v),
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        final step = switch (event.logicalKey) {
          LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowUp => 1,
          LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowDown => -1,
          _ => 0,
        };
        if (step == 0) return KeyEventResult.ignored;
        widget.onStep(step);
        return KeyEventResult.handled;
      },
      child: Semantics(
        container: true,
        slider: true,
        label: widget.label,
        value: widget.value,
        increasedValue: '+',
        decreasedValue: '-',
        onIncrease: () => widget.onStep(1),
        onDecrease: () => widget.onStep(-1),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: _focused && FocusManager.instance.highlightMode == FocusHighlightMode.traditional
                ? Border.all(color: tones.mark, width: 3)
                : null,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Cada barra es una gota que cuelga; su largo son los minutos.
class _Drips extends StatelessWidget {
  const _Drips({required this.controller, required this.data});
  final PeriodStatisticsController controller;
  final PeriodStatistics data;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    final scaler = MediaQuery.textScalerOf(context);
    final bars = data.barSeconds;
    final selected = (controller.selectedBar ?? data.bestBar ?? 0).clamp(0, bars.length - 1);
    final future = bars.indexed
        .where((b) => data.barStart(b.$1).isAfter(controller.now))
        .map((b) => b.$1)
        .firstOrNull ?? bars.length;
    void select(int i) {
      if (i != selected && i >= 0 && i < future) controller.selectBar(i);
    }

    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      final plot = math.min(width, 760.0), left = (width - plot) / 2;
      final painter = _DripsPainter(
        bars: bars,
        day: data.period == StatsPeriod.day,
        selected: selected,
        future: future,
        labels: [for (var i = 0; i < 7; i++) weekdayInitial(l10n, i)],
        valueLabel: '${statsBarLabel(l10n, data, selected)}: ${gotaLongTime(bars[selected])}',
        tones: tones,
        scaler: scaler,
        left: left,
        plot: plot,
        grow: 1,
      );
      return _Adjustable(
        label: data.period == StatsPeriod.day ? l10n.statsBarsHours : l10n.statsBarsDays,
        value: '${statsBarLabel(l10n, data, selected)}, ${gotaLongTime(bars[selected])}',
        onStep: (d) => select(selected + d),
        child: GestureDetector(
          key: const Key('gota_drips'),
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => select(painter.barAt(d.localPosition.dx)),
          onHorizontalDragUpdate: (d) => select(painter.barAt(d.localPosition.dx)),
          child: RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              key: ValueKey((data.period, data.start)),
              tween: Tween(begin: .35, end: 1),
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 500),
              curve: kGotaEase,
              builder: (_, grow, __) =>
                  CustomPaint(size: Size(width, painter.height), painter: painter.at(grow)),
            ),
          ),
        ),
      );
    });
  }
}

class _DripsPainter extends CustomPainter {
  const _DripsPainter({
    required this.bars,
    required this.day,
    required this.selected,
    required this.future,
    required this.labels,
    required this.valueLabel,
    required this.tones,
    required this.scaler,
    required this.left,
    required this.plot,
    required this.grow,
  });

  final List<int> bars;
  final bool day;
  final int selected;
  final int future;
  final List<String> labels;
  final String valueLabel;
  final GotaTones tones;
  final TextScaler scaler;
  final double left;
  final double plot;
  final double grow;

  _DripsPainter at(double grow) => _DripsPainter(
        bars: bars,
        day: day,
        selected: selected,
        future: future,
        labels: labels,
        valueLabel: valueLabel,
        tones: tones,
        scaler: scaler,
        left: left,
        plot: plot,
        grow: grow,
      );

  // Entera: con decimales se vería una junta entre la cabecera y la tinta.
  double get _label => (scaler.scale(14) * 1.4 + 6).ceilToDouble();
  double get _base => _label + 12;
  double get _tall => day ? 170 : 200;
  double get height => _base + _tall + scaler.scale(16) * 1.4 + 20;

  double get _from => left + (day ? 18 : 10);
  double get _span => plot - (day ? 70 : 64);
  double get _step => _span / bars.length;
  double _x(int i) => _from + _step * (i + .5);
  int barAt(double x) => ((x - _from) / _step).floor().clamp(0, bars.length - 1);

  void _text(Canvas canvas, String text, TextStyle style, Offset at, {double align = .5, Color? halo}) {
    TextPainter build(TextStyle s) =>
        TextPainter(text: TextSpan(text: text, style: s), textDirection: TextDirection.ltr, textScaler: scaler)
          ..layout();
    final painter = build(style);
    final offset = Offset(at.dx - painter.width * align, at.dy);
    if (halo != null) {
      final outline = build(TextStyle(
        fontFamily: style.fontFamily,
        fontWeight: style.fontWeight,
        fontSize: style.fontSize,
        height: style.height,
        letterSpacing: style.letterSpacing,
        foreground: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeJoin = StrokeJoin.round
          ..color = halo,
      ));
      outline.paint(canvas, offset);
      outline.dispose();
    }
    painter.paint(canvas, offset);
    painter.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final longest = bars.fold(0, math.max);
    final stepSeconds = gotaGuideStep(longest);
    final scale = math.max(longest, stepSeconds);
    double lengthOf(int s) => s / scale * _tall;

    // Las etiquetas van dentro de la cabecera; de su borde cuelga la tinta.
    canvas.drawRect(Rect.fromLTWH(0, -1, size.width, _label + 1.5), Paint()..color = tones.zone);
    final ink = Paint()..color = _edgeColor(tones);

    final dots = Paint()
      ..color = tones.line
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var s = stepSeconds; s <= scale; s += stepSeconds) {
      final y = _base + lengthOf(s);
      for (var x = left + 12; x < _from + _span; x += 7) {
        canvas.drawLine(Offset(x, y), Offset(x + .1, y), dots);
      }
      _text(canvas, gotaLongTime(s), GotaType.text(12.5, tones.muted), Offset(left + plot - 8, y - scaler.scale(8.5)),
          align: 1);
    }

    canvas.drawRect(Rect.fromLTWH(0, _label, size.width, 12.5), ink);
    final radius = day ? math.min(9.0, _step * .42) : math.min(24.0, _step * .34);
    for (var i = 0; i < bars.length; i++) {
      if (bars[i] == 0) continue;
      final length = math.max(3.0, lengthOf(bars[i]) * grow);
      final chosen = i == selected;
      final face = chosen && !day && tones.character && length > radius * 2 + 14;
      canvas.drawPath(
        drip(_x(i), _base, radius, length, day ? 3 : 12),
        chosen && !face ? (Paint()..color = tones.mark) : ink,
      );
      if (face) {
        canvas.save();
        canvas.translate(_x(i), _base + length - radius - 2);
        paintGotaFace(canvas, bars[i] == longest ? GotaFace.happy : GotaFace.looking, tones.eye, tones.ink,
            scale: radius / 16 * .6);
        canvas.restore();
      }
    }

    if (day) {
      for (final h in const [0, 6, 12, 18]) {
        _text(canvas, '$h h', GotaType.strong(14, tones.onZone), Offset(_x(h), 2), align: h == 0 ? .2 : .5);
      }
    } else {
      for (var i = 0; i < labels.length; i++) {
        final chosen = i == selected;
        _text(
          canvas,
          labels[i],
          (chosen ? GotaType.heading(14, tones.onZone) : GotaType.strong(14, i >= future ? tones.onZoneMuted : tones.onZone))
              .copyWith(
            decoration: chosen ? TextDecoration.underline : null,
            decorationColor: tones.onZone,
            decorationThickness: 2.4,
          ),
          Offset(_x(i), 2),
        );
      }
    }

    // El valor se escribe debajo de las gotas que tenga encima.
    final probe = TextPainter(
      text: TextSpan(text: valueLabel, style: GotaType.heading(16, tones.text)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final half = probe.width / 2;
    probe.dispose();
    final double x =
        _x(selected).clamp(left + 12 + half, math.max(left + 12 + half, left + plot - 12 - half)).toDouble();
    var below = 0.0;
    for (var i = 0; i < bars.length; i++) {
      if ((_x(i) - x).abs() < half + radius) below = math.max(below, lengthOf(bars[i]));
    }
    _text(canvas, valueLabel, GotaType.heading(16, tones.text), Offset(x, _base + below + 8), halo: tones.paper);
  }

  @override
  bool shouldRepaint(_DripsPainter old) =>
      old.grow != grow ||
      old.selected != selected ||
      old.bars != bars ||
      old.tones != tones ||
      old.plot != plot ||
      old.left != left ||
      old.scaler != scaler;
}

/// Cada día es un vaso; el nivel de tinta son los minutos.
class _Calendar extends StatelessWidget {
  const _Calendar({required this.controller, required this.data});
  final PeriodStatisticsController controller;
  final PeriodStatistics data;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    final bars = data.barSeconds;
    final longest = bars.fold(0, math.max);
    final selected = (controller.selectedBar ?? data.bestBar ?? 0).clamp(0, bars.length - 1);
    final lead = data.start.weekday - 1;
    final rows = ((lead + bars.length) / 7).ceil();

    Widget cell(int i) {
      if (i < 0 || i >= bars.length) return const SizedBox.shrink();
      final future = data.barStart(i).isAfter(controller.now);
      final chosen = i == selected;
      return GotaTap(
        key: Key('statistics_bar_$i'),
        onTap: future || chosen ? null : () => controller.selectBar(i),
        selected: chosen,
        sink: false,
        radius: 16,
        label: '${statsBarLabel(l10n, data, i)}, '
            '${bars[i] == 0 ? GotaStrings.noMusic.of(context) : gotaLongTime(bars[i])}',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(
            children: [
              CustomPaint(
                size: const Size.square(44),
                painter: _GlassPainter(
                    longest == 0 ? 0 : bars[i] / longest, future ? tones.line : tones.text, tones, chosen),
              ),
              Text('${i + 1}',
                  style: chosen
                      ? GotaType.heading(13, tones.text)
                      : future
                          ? GotaType.text(13, tones.muted)
                          : GotaType.strong(13, tones.text)),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 0),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(weekdayInitial(l10n, i),
                        textAlign: TextAlign.center, style: GotaType.strong(13, tones.muted)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          for (var r = 0; r < rows; r++)
            Row(children: [for (var c = 0; c < 7; c++) Expanded(child: cell(r * 7 + c - lead))]),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(child: Text(statsBarLabel(l10n, data, selected), style: GotaType.text(17, tones.text))),
                const SizedBox(width: 12),
                Text(bars[selected] == 0 ? GotaStrings.noMusic.of(context) : gotaLongTime(bars[selected]),
                    style: GotaType.heading(17, tones.text)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  const _GlassPainter(this.level, this.outline, this.tones, this.selected);
  final double level;
  final Color outline;
  final GotaTones tones;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    const r = 18.0;
    final glass = Rect.fromCircle(center: center, radius: r);
    if (level > 0) {
      canvas.save();
      canvas.clipPath(Path()..addOval(glass));
      canvas.drawRect(
          Rect.fromLTRB(glass.left, glass.bottom - r * 2 * level, glass.right, glass.bottom), Paint()..color = tones.ink);
      canvas.restore();
    }
    final line = Paint()..style = PaintingStyle.stroke;
    canvas.drawCircle(
        center,
        r - .9,
        line
          ..strokeWidth = 1.8
          ..color = outline);
    if (selected) {
      canvas.drawCircle(
          center,
          r + 2.4,
          line
            ..strokeWidth = 3.4
            ..color = tones.mark);
    }
  }

  @override
  bool shouldRepaint(_GlassPainter old) =>
      old.level != level || old.outline != outline || old.selected != selected || old.tones != tones;
}

/// Reloj de 24 horas: la tinta salpica hacia fuera en las horas con música.
class _ClockPainter extends CustomPainter {
  const _ClockPainter(this.hours, this.selected, this.tones, this.scaler);
  final List<int> hours;
  final int selected;
  final GotaTones tones;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    const ring = 60.0;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 344);
    final longest = math.max(1, hours.fold(0, math.max));
    double reach(int s) => s == 0 ? 0 : 14 + s / longest * 62;
    canvas.drawCircle(
      Offset.zero,
      ring - 3,
      Paint()
        ..color = tones.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7,
    );
    for (var h = 0; h < 24; h++) {
      if (hours[h] == 0) continue;
      canvas.save();
      canvas.rotate((h * 15 + 7.5) * math.pi / 180);
      canvas.drawPath(_splash(ring - 2, reach(hours[h])), Paint()..color = h == selected ? tones.mark : tones.ink);
      canvas.restore();
    }
    void text(String value, TextStyle style, Offset center, double maxWidth) {
      final painter = TextPainter(
          text: TextSpan(text: value, style: style), textDirection: TextDirection.ltr, textScaler: scaler)
        ..layout();
      final fit = math.min(1.0, maxWidth / painter.width);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(fit);
      painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
      canvas.restore();
      painter.dispose();
    }

    final axis = GotaType.text(12.5, tones.muted);
    for (final (h, dx, dy) in const [(0, 0, -1), (6, 1, 0), (12, 0, 1), (18, -1, 0)]) {
      final double out = math.max(reach(hours[h]), reach(hours[(h + 23) % 24]));
      text('$h h', axis, dx == 0 ? Offset(0, dy * (78 + out)) : Offset(dx * 156, 0), 40);
    }
    text('$selected h', GotaType.title(28, tones.text), const Offset(0, -10), 88);
    text(gotaLongTime(hours[selected]), GotaType.strong(14.5, tones.text), const Offset(0, 17), 92);
  }

  static Path _splash(double from, double length) {
    const w = 15.0;
    final y = -from - length;
    return Path()
      ..moveTo(-5, -from)
      ..lineTo(-4, -from - 5)
      ..lineTo(-w * .5, y + w * .8)
      ..arcToPoint(Offset(w * .5, y + w * .8), radius: const Radius.circular(w * .55), largeArc: true)
      ..lineTo(4, -from - 5)
      ..lineTo(5, -from)
      ..close();
  }

  @override
  bool shouldRepaint(_ClockPainter old) =>
      old.hours != hours || old.selected != selected || old.tones != tones || old.scaler != scaler;
}
