import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'rack_kit.dart';
import 'rack_look.dart';

/// Una canción vista de canto: su ancho es lo que dura.
class Spine {
  final String id;
  final String title;
  final int seconds;
  final String? coverPath;
  final String? coverUrl;
  const Spine({required this.id, required this.title, required this.seconds, this.coverPath, this.coverUrl});
}

/// Qué lomos caben en [width] sin quedar más finos que [minWidth]: si no entran
/// todos, los que rodean a [current].
({int start, int end}) spineWindow(int count, double width, {double minWidth = 5, int? current}) {
  if (count == 0) return (start: 0, end: 0);
  final room = math.max(1, width ~/ minWidth);
  if (count <= room) return (start: 0, end: count);
  final start = ((current ?? 0) - room ~/ 2).clamp(0, count - room);
  return (start: start, end: start + room);
}

/// La tira de lomos de una carpeta. Con [onTap] cada lomo se puede tocar.
class SpineStrip extends StatelessWidget {
  final List<Spine> spines;
  final String? playingId;
  final double height;
  final double playingWeight;
  final void Function(Spine spine)? onTap;

  const SpineStrip({
    super.key,
    required this.spines,
    this.playingId,
    this.height = 52,
    this.playingWeight = 2.4,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final playing = playingId == null ? -1 : spines.indexWhere((s) => s.id == playingId);
    return SizedBox(
      height: height,
      child: ColoredBox(
        color: p.line,
        child: LayoutBuilder(builder: (context, box) {
          final w = spineWindow(spines.length, box.maxWidth, current: playing < 0 ? null : playing);
          return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = w.start; i < w.end; i++) ...[
              if (i > w.start) const SizedBox(width: 1),
              Expanded(
                flex: ((spines[i].seconds.clamp(40, 900)) * (i == playing ? playingWeight : 1)).round(),
                child: _spine(context, spines[i], i == playing, p),
              ),
            ],
          ]);
        }),
      ),
    );
  }

  Widget _spine(BuildContext context, Spine s, bool playing, RackPaint p) {
    final hasCover = (s.coverPath ?? '').isNotEmpty || (s.coverUrl ?? '').isNotEmpty;
    final Widget face = hasCover
        ? LayoutBuilder(
            builder: (context, box) => ClipRect(
              child: OverflowBox(
                maxWidth: math.max(height, box.maxWidth),
                minWidth: math.max(height, box.maxWidth),
                child: RackCover(path: s.coverPath, url: s.coverUrl, title: s.title, size: math.max(height, box.maxWidth)),
              ),
            ),
          )
        : CustomPaint(painter: _SpinePainter(spineHue(s.title)));
    final body = Stack(fit: StackFit.expand, children: [
      face,
      if (playing) Align(alignment: Alignment.bottomCenter, child: Container(height: 5, color: p.lamp)),
    ]);
    if (onTap == null) return body;
    return Tooltip(
      message: s.title,
      child: Semantics(
        button: true,
        label: s.title,
        child: InkWell(onTap: () => onTap!(s), child: body),
      ),
    );
  }
}

class _SpinePainter extends CustomPainter {
  final double hue;
  const _SpinePainter(this.hue);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = HSLColor.fromAHSL(1, hue, .38, .32).toColor());
    canvas.drawRect(Rect.fromLTWH(0, size.height * .16, size.width, size.height * .12),
        Paint()..color = HSLColor.fromAHSL(1, (hue + 40) % 360, .5, .5).toColor());
    canvas.drawRect(Rect.fromLTWH(0, size.height * .78, size.width, size.height * .05),
        Paint()..color = HSLColor.fromAHSL(1, (hue + 200) % 360, .4, .65).toColor());
  }

  @override
  bool shouldRepaint(_SpinePainter old) => old.hue != hue;
}

/// Un número en tambores, como el contador de una grabadora.
class DrumNumber extends StatelessWidget {
  final int value;
  final int digits;
  final double height;

  const DrumNumber({super.key, required this.value, required this.digits, this.height = 40});

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final still = MediaQuery.disableAnimationsOf(context);
    final text = '$value'.padLeft(digits, '0');
    final significant = '$value'.length;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final (i, d) in text.characters.indexed) ...[
        if (i > 0) const SizedBox(width: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: Container(
            width: height * .7,
            height: height,
            color: Color.lerp(p.well, p.wellInk, .1),
            child: Stack(fit: StackFit.expand, children: [
              AnimatedSwitcher(
                duration: Duration(milliseconds: still ? 0 : 260),
                transitionBuilder: (child, animation) => SlideTransition(
                    position: Tween(begin: const Offset(0, .9), end: Offset.zero).animate(animation), child: child),
                child: Center(
                  key: ValueKey(d),
                  child: Text(
                    d,
                    textScaler: TextScaler.noScaling,
                    style: RackType.digits(
                      i < text.length - significant ? p.wellInk2 : p.wellInk,
                      size: height * .72,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, .3, .7, 1],
                    colors: [
                      Colors.black.withValues(alpha: p.dark ? .42 : .2),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withValues(alpha: p.dark ? .42 : .2),
                    ],
                  ),
                ),
              ),
            ]),
          ),
        ),
      ],
    ]);
  }
}

/// Horas y minutos en tambores.
class DrumTime extends StatelessWidget {
  final int seconds;
  final double height;
  final Color? unitColor;
  const DrumTime({super.key, required this.seconds, this.height = 40, this.unitColor});

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final hours = seconds ~/ 3600, minutes = seconds % 3600 ~/ 60;
    final unit = RackType.label(unitColor ?? p.wellInk2, size: math.max(12, height * .3));
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        DrumNumber(value: hours, digits: hours > 99 ? 3 : 2, height: height),
        Padding(padding: const EdgeInsets.fromLTRB(5, 0, 9, 3), child: Text('h', style: unit)),
        DrumNumber(value: minutes, digits: 2, height: height),
        Padding(padding: const EdgeInsets.fromLTRB(5, 0, 0, 3), child: Text('min', style: unit)),
      ]),
    );
  }
}

/// La marca de escala más alta que cubre [max], en segundos y redonda.
int gaugeCeiling(int max) {
  const steps = [600, 1200, 1800, 3600, 7200, 10800, 14400, 21600, 28800, 43200, 86400];
  for (final s in steps) {
    if (max <= s) return s;
  }
  return (max / 86400).ceil() * 86400;
}

String gaugeMark(int seconds) => seconds % 3600 == 0 ? '${seconds ~/ 3600} h' : '${seconds ~/ 60} min';

/// Barras de segmentos encendidos. Tocar una la elige.
class LedBars extends StatelessWidget {
  final List<int> values;
  final int? selected;
  final ValueChanged<int>? onSelected;

  /// Etiqueta bajo la barra; vacía si no lleva.
  final String Function(int index) axis;
  final String Function(int index) describe;
  final double height;
  final bool showScale;

  const LedBars({
    super.key,
    required this.values,
    this.selected,
    this.onSelected,
    required this.axis,
    required this.describe,
    this.height = 150,
    this.showScale = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final top = gaugeCeiling(values.fold(0, math.max));
    final scale = RackType.digits(p.wellInk2, size: 11);
    final axisHeight = MediaQuery.textScalerOf(context).scale(13) + 6;
    return SizedBox(
      height: height,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Column(children: [
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _LedPainter(values, top, selected, p.lamp, p.wellInk.withValues(alpha: .62),
                        p.wellInk.withValues(alpha: .1)),
                  ),
                ),
                if (onSelected != null)
                  Row(children: [
                    for (var i = 0; i < values.length; i++)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: i == selected,
                          label: describe(i),
                          child: InkWell(
                            onTap: () => onSelected!(i),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                  ]),
              ]),
            ),
            SizedBox(
              height: axisHeight,
              child: ExcludeSemantics(
                child: LayoutBuilder(builder: (context, box) {
                  final slot = box.maxWidth / math.max(1, values.length);
                  return Stack(clipBehavior: Clip.none, children: [
                    for (var i = 0; i < values.length; i++)
                      if (axis(i).isNotEmpty)
                        Positioned(
                          left: slot * i - 20,
                          width: slot + 40,
                          top: 4,
                          child: Text(axis(i),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              style: RackType.digits(i == selected ? p.wellInk : p.wellInk2, size: 11.5)),
                        ),
                  ]);
                }),
              ),
            ),
          ]),
        ),
        if (showScale)
          Padding(
            padding: EdgeInsets.only(left: 6, bottom: axisHeight),
            child: ExcludeSemantics(
              child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(gaugeMark(top), style: scale),
                Text(gaugeMark(top ~/ 2), style: scale),
                Text('0', style: scale),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _LedPainter extends CustomPainter {
  final List<int> values;
  final int top;
  final int? selected;
  final Color lamp, lit, unlit;
  const _LedPainter(this.values, this.top, this.selected, this.lamp, this.lit, this.unlit);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const seg = 5.0, gap = 2.0;
    final slot = size.width / values.length;
    final bar = math.min(34.0, slot * (values.length > 12 ? .74 : .66));
    final rows = math.max(1, (size.height + gap) ~/ (seg + gap));
    final paint = Paint();
    for (var i = 0; i < values.length; i++) {
      final on = values[i] == 0 ? 0 : math.max(1, (values[i] / top * rows).round());
      final x = slot * i + (slot - bar) / 2;
      for (var r = 0; r < rows; r++) {
        final y = size.height - seg - r * (seg + gap);
        // Las apagadas sólo se insinúan una de cada dos: la gráfica respira.
        if (r >= on && r.isOdd) continue;
        paint.color = r < on ? (i == selected ? lamp : lit) : unlit;
        canvas.drawRect(Rect.fromLTWH(x, y, bar, seg), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_LedPainter old) =>
      old.values != values || old.selected != selected || old.lamp != lamp || old.lit != lit || old.top != top;
}

/// La tira de papel de un registrador: lo escuchado en cada hora del día.
class ChartRecorder extends StatelessWidget {
  final List<int> hours;
  final double height;
  final String semantics;
  const ChartRecorder({super.key, required this.hours, this.height = 112, required this.semantics});

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final trace = p.accentText.computeLuminance() < .3 ? p.accentText : p.needle;
    final pen = p.needle == p.lamp && p.dark ? p.onLabel : trace;
    final axis = RackType.digits(p.ink2, size: 11.5);
    return Semantics(
      label: semantics,
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: height,
            child: RepaintBoundary(child: CustomPaint(painter: _PaperPainter(hours, p.label, p.onLabel, pen))),
          ),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final h in const [0, 6, 12, 18, 24]) Text('$h h', style: axis),
          ]),
        ]),
      ),
    );
  }
}

class _PaperPainter extends CustomPainter {
  final List<int> hours;
  final Color paper, grid, pen;
  const _PaperPainter(this.hours, this.paper, this.grid, this.pen);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = paper);
    final line = Paint()
      ..color = grid.withValues(alpha: .13)
      ..strokeWidth = 1;
    for (var i = 1; i < 8; i++) {
      canvas.drawLine(Offset(size.width * i / 8, 0), Offset(size.width * i / 8, size.height), line);
    }
    for (var i = 1; i < 4; i++) {
      canvas.drawLine(Offset(0, size.height * i / 4), Offset(size.width, size.height * i / 4), line);
    }
    final top = hours.fold(0, math.max);
    if (top == 0) return;
    Offset at(int i) =>
        Offset(size.width * (i + .5) / hours.length, size.height - 6 - (size.height - 18) * hours[i] / top);
    final path = Path()..moveTo(0, size.height - 6);
    var previous = Offset(0, size.height - 6);
    void curve(Offset to) {
      final mid = (previous.dx + to.dx) / 2;
      path.cubicTo(mid, previous.dy, mid, to.dy, to.dx, to.dy);
      previous = to;
    }

    for (var i = 0; i < hours.length; i++) {
      curve(at(i));
    }
    curve(Offset(size.width, size.height - 6));
    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = pen.withValues(alpha: .13));
    canvas.drawPath(
        path,
        Paint()
          ..color = pen
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round);
    canvas.drawCircle(at(hours.indexOf(top)), 5, Paint()..color = pen);
  }

  @override
  bool shouldRepaint(_PaperPainter old) => old.hours != hours || old.paper != paper || old.pen != pen;
}
