import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/period_statistics.dart';
import 'sumi_art.dart';
import 'sumi_look.dart';
import 'sumi_parts.dart';

/// Escalones del eje, en minutos: el primero que cubre el máximo.
int sumiAxisMinutes(double minutes) {
  const steps = [5, 10, 15, 20, 30, 40, 60, 90, 120, 180, 240, 300, 420, 600, 900, 1200, 1440];
  for (final step in steps) {
    if (step >= minutes) return step;
  }
  return (minutes / 60).ceil() * 60;
}

int sumiTopIndex(List<int> values) {
  var top = 0;
  for (var i = 1; i < values.length; i++) {
    if (values[i] > values[top]) top = i;
  }
  return top;
}

String _axis(int m) => m > 60 && m % 60 > 0 ? '${m ~/ 60} h ${m % 60}' : sumiSpan(m * 60);

/// Bloque de medida exacta con los cantos tallados a mano. Con [notch] lleva
/// además unas muescas de gubia.
Path sumiBlock(double x, double y, double w, double h, int seed, {bool notch = false}) {
  var s = seed * 7919 + 13;
  double a() => (s = (s * 16807) % 2147483647) / 2147483647 - .5;
  final p = <Offset>[];
  final tall = h > w;
  final n = math.max(2, ((tall ? h : w) / 13).round());
  if (tall) {
    p.addAll([Offset(x + a(), y), Offset(x + w * .5, y), Offset(x + w + a(), y)]);
    for (var i = 1; i < n; i++) {
      p.add(Offset(x + w + a() * 1.6, y + h * i / n));
    }
    p.addAll([Offset(x + w, y + h), Offset(x, y + h)]);
    for (var i = n - 1; i > 0; i--) {
      p.add(Offset(x + a() * 1.6, y + h * i / n));
    }
  } else {
    p.add(Offset(x, y + a()));
    for (var i = 1; i < n; i++) {
      p.add(Offset(x + w * i / n, y + a() * 1.4));
    }
    p.addAll([Offset(x + w, y), Offset(x + w, y + h)]);
    for (var i = n - 1; i > 0; i--) {
      p.add(Offset(x + w * i / n, y + h + a() * 1.4));
    }
    p.add(Offset(x, y + h + a()));
  }
  final path = Path()
    ..fillType = PathFillType.evenOdd
    ..addPolygon(p, true);
  if (notch && h > 34 && w > 14) {
    for (final k in const [.28, .52, .78]) {
      final cx = x + w * (k + a() * .1);
      final l = math.min(46.0, h * (.16 + (a() + .5) * .3)), y0 = y + 6 + (a() + .5) * 5;
      path.addPolygon(
          [Offset(cx, y0), Offset(cx - .9, y0 + l * .4), Offset(cx, y0 + l), Offset(cx + .9, y0 + l * .5)], true);
    }
  }
  return path;
}

void _write(Canvas canvas, String text, Offset at,
    {double size = 14, Color color = sumiInk, bool bold = false, double align = .5}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: sumiText(size, color, weight: bold ? FontWeight.w700 : FontWeight.w500, height: 1)),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, at - Offset(painter.width * align, painter.height / 2));
  painter.dispose();
}

/// Barras de un día (24) o de una semana (7), sobre una lámina de 342 de ancho.
class SumiBars extends CustomPainter {
  static const _w = 342.0, _h = 150.0, _plot = _w - 50, _top = 8.0;
  static const aspect = _w / (_top + _h + 42);

  final List<int> seconds;
  final int selected;
  final bool day;
  final List<String> labels;
  SumiBars({required this.seconds, required this.selected, required this.day, required this.labels});

  static int? hit(Offset at, Size size, int count) =>
      (at.dx / size.width * _w / _plot * count).floor().clamp(0, count - 1);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / _w)
      ..translate(0, _top);
    final ink = Paint()..color = sumiInk;
    final rule = Paint()
      ..color = sumiInk.withValues(alpha: .38)
      ..strokeWidth = .8;
    final max = sumiAxisMinutes(seconds.reduce(math.max) / 60);
    for (final v in max.isEven ? [max, max ~/ 2] : [max]) {
      final y = _h - _h * v / max;
      canvas.drawLine(Offset(0, y), Offset(_plot, y), rule);
      _write(canvas, _axis(v), Offset(_w, y), align: 1);
    }
    final n = seconds.length, step = _plot / n, w = day ? 8.5 : 25.0;
    for (var i = 0; i < n; i++) {
      final cx = step * (i + .5), h = _h * seconds[i] / 60 / max;
      if (h > 0) canvas.drawPath(sumiBlock(cx - w / 2, _h - h, w, h, i + 1, notch: true), ink);
      if (!day) _write(canvas, labels[i], Offset(cx, _h + 17), bold: i == selected, size: 15);
    }
    if (day) {
      for (var i = 0; i < 4; i++) {
        final x = step * i * 6;
        canvas.drawLine(Offset(x, _h), Offset(x, _h + 7), ink..strokeWidth = 1.4);
        _write(canvas, labels[i], Offset(x, _h + 17), align: 0);
      }
    }
    canvas.drawPath(sumiBlock(-4, _h, _plot + 8, 2.6, 40), ink);
    final x = step * (selected + .5), y = _h + (day ? 27 : 28);
    canvas.drawPath(Path()..addPolygon([Offset(x, y), Offset(x - 5, y + 8), Offset(x + 5, y + 8)], true), ink);
  }

  @override
  bool shouldRepaint(SumiBars old) => old.seconds != seconds || old.selected != selected || old.day != day;
}

/// El mes: un disco de tinta por día, de área proporcional a lo escuchado.
class SumiCalendar extends CustomPainter {
  static const _w = 342.0, _cell = _w / 7, _row = 47.0, _head = 22.0;

  final PeriodStatistics data;
  final int selected;
  final DateTime now;
  final List<String> initials;
  SumiCalendar({required this.data, required this.selected, required this.now, required this.initials});

  static int _lead(PeriodStatistics data) => data.start.weekday - 1;
  static double _height(PeriodStatistics data) => _head + _row * ((_lead(data) + data.barSeconds.length) / 7).ceil() + 4;
  static double aspect(PeriodStatistics data) => _w / _height(data);

  static int? hit(Offset at, Size size, PeriodStatistics data) {
    final k = _w / size.width;
    final row = ((at.dy * k - _head) / _row).floor();
    if (row < 0) return null;
    final i = row * 7 + (at.dx * k / _cell).floor().clamp(0, 6) - _lead(data);
    return i < 0 || i >= data.barSeconds.length ? null : i;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _w);
    final ink = Paint()..color = sumiInk;
    final max = math.max(1, data.barSeconds.reduce(math.max));
    for (var i = 0; i < 7; i++) {
      _write(canvas, initials[i], Offset(_cell * (i + .5), 8));
    }
    for (var i = 0; i < data.barSeconds.length; i++) {
      final slot = _lead(data) + i;
      final cx = _cell * (slot % 7 + .5), y = _head + _row * (slot ~/ 7);
      final day = data.barStart(i);
      _write(canvas, '${day.day}', Offset(cx, y + 7), size: 13, bold: i == selected);
      final r = 14.5 * math.sqrt(data.barSeconds[i] / max);
      if (r > 0) {
        var s = i * 97 + 5;
        canvas.drawPath(
          Path()
            ..addPolygon([
              for (var k = 0; k < 22; k++)
                () {
                  s = s * 16807 % 2147483647;
                  final q = r * (1 + (s / 2147483647 - .5) * .07), g = k / 22 * 2 * math.pi;
                  return Offset(cx + q * math.cos(g), y + 29 + q * math.sin(g));
                }(),
            ], true),
          ink,
        );
      } else if (!day.isAfter(now)) {
        canvas.drawRect(Rect.fromLTWH(cx - 6, y + 28, 12, 1.6), ink);
      }
      if (i == selected) {
        canvas.drawRRect(
          RRect.fromLTRBR(
              cx - _cell / 2 + 2, y - 2, cx + _cell / 2 - 2, y - 2 + _row, const Radius.circular(7)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = sumiInk,
        );
      }
    }
  }

  @override
  bool shouldRepaint(SumiCalendar old) => old.data != data || old.selected != selected;
}

/// Reloj de sol: 24 rayos, mediodía arriba y medianoche abajo.
class SumiDial extends CustomPainter {
  static const _w = 344.0, _h = 332.0, _r0 = 50.0, _r1 = 122.0;
  static const aspect = _w / _h;

  final List<int> seconds;
  final int hour;
  final String value, hourLabel, noon, midnight, morning, evening;
  final Color ink;
  final SumiInks inks;
  SumiDial({
    required this.seconds,
    required this.hour,
    required this.value,
    required this.hourLabel,
    required this.noon,
    required this.midnight,
    required this.morning,
    required this.evening,
    required this.ink,
    required this.inks,
  }) : super(repaint: SumiArt.ready);

  static int? hit(Offset at, Size size) {
    final k = _w / size.width;
    final x = at.dx * k - _w / 2, y = at.dy * k - 164;
    if (math.sqrt(x * x + y * y) < 30) return null;
    return (((math.atan2(y, x) * 180 / math.pi - 90 + 720) % 360) / 15).floor() % 24;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / _w)
      ..translate(_w / 2, 164);
    final max = sumiAxisMinutes(seconds.reduce(math.max) / 60);
    double at(double minutes) => _r0 + (_r1 - _r0) * minutes / max;
    final rule = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..color = ink.withValues(alpha: .32);
    canvas
      ..drawCircle(Offset.zero, at(max / 2), rule)
      ..drawCircle(Offset.zero, at(max.toDouble()), rule);
    final tick = Paint()
      ..color = ink
      ..strokeWidth = 1.5;
    canvas
      ..drawLine(const Offset(-128, 0), const Offset(-116, 0), tick)
      ..drawLine(const Offset(116, 0), const Offset(128, 0), tick)
      ..drawLine(const Offset(0, -140), const Offset(0, -126), tick)
      ..drawLine(const Offset(0, 126), const Offset(0, 140), tick);
    for (var i = 0; i < 24; i++) {
      final l = at(seconds[i] / 60) - _r0;
      if (l <= 0) continue;
      final w = i == hour ? 10.4 : 7.6;
      canvas
        ..save()
        ..rotate(((i + .5) * 15 + 180) * math.pi / 180)
        ..drawPath(sumiBlock(-w / 2, -_r0 - l, w, l, i + 60), Paint()..color = ink)
        ..restore();
    }
    final art = SumiArt.ready.value;
    if (art != null) {
      canvas
        ..save()
        ..scale(.46);
      art.paint(canvas, 'sol', inks);
      canvas.restore();
    }
    final a = ((hour + .5) * 15 + 90) * math.pi / 180;
    canvas.drawLine(Offset(39 * math.cos(a), 39 * math.sin(a)), Offset(46 * math.cos(a), 46 * math.sin(a)),
        Paint()
          ..color = sumiInk
          ..strokeWidth = 4);
    _write(canvas, hourLabel, const Offset(0, -8), size: 15, bold: true);
    _write(canvas, value, const Offset(0, 10), size: 14);
    _write(canvas, noon, const Offset(0, -152), color: ink);
    _write(canvas, midnight, const Offset(0, 155), color: ink);
    _write(canvas, morning, const Offset(-172, -14), color: ink, align: 0);
    _write(canvas, evening, const Offset(172, -14), color: ink, align: 1);
    final k = at(max.toDouble()) * .72;
    _write(canvas, _axis(max), Offset(k + 6, k + 8), color: ink, size: 13, align: 0);
  }

  @override
  bool shouldRepaint(SumiDial old) =>
      old.seconds != seconds || old.hour != hour || old.ink != ink || old.inks != inks || old.value != value;
}

class SumiInkBar extends CustomPainter {
  final double fraction;
  final int seed;
  final Color ink;
  SumiInkBar(this.fraction, this.seed, this.ink);
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      sumiBlock(0, 1, math.max(3, size.width * fraction.clamp(0, 1)), 5, seed), Paint()..color = ink);
  @override
  bool shouldRepaint(SumiInkBar old) => old.fraction != fraction || old.ink != ink;
}

/// Gráfica que se lee tocando, arrastrando o con las flechas del teclado.
class SumiPick extends StatelessWidget {
  final String label;
  final String Function(int index) valueAt;
  final int count, index;
  final bool wraps;
  final ValueChanged<int> onPick;
  final int? Function(Offset at, Size size) hit;
  final Widget child;
  const SumiPick({
    super.key,
    required this.label,
    required this.valueAt,
    required this.count,
    required this.index,
    required this.onPick,
    required this.hit,
    required this.child,
    this.wraps = false,
  });

  int _next(int delta) => wraps ? (index + delta + count) % count : (index + delta).clamp(0, count - 1);

  void _move(int delta) => onPick(_next(delta));

  @override
  Widget build(BuildContext context) => Semantics(
        slider: true,
        label: label,
        value: valueAt(index),
        // Flutter exige anunciar los valores vecinos junto con las acciones.
        increasedValue: valueAt(_next(1)),
        decreasedValue: valueAt(_next(-1)),
        onIncrease: () => _move(1),
        onDecrease: () => _move(-1),
        child: Focus(
          onKeyEvent: (node, event) {
            if (event is KeyUpEvent) return KeyEventResult.ignored;
            final delta = switch (event.logicalKey) {
              LogicalKeyboardKey.arrowRight => 1,
              LogicalKeyboardKey.arrowLeft => -1,
              _ => 0,
            };
            if (delta == 0) return KeyEventResult.ignored;
            _move(delta);
            return KeyEventResult.handled;
          },
          child: Builder(builder: (context) {
            final focused = Focus.of(context).hasPrimaryFocus;
            void pick(Offset at) {
              final i = hit(at, context.size!);
              if (i != null) onPick(i);
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => pick(d.localPosition),
              onHorizontalDragUpdate: (d) => pick(d.localPosition),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: focused
                      ? Border.all(color: DefaultTextStyle.of(context).style.color ?? sumiInk, width: 2)
                      : null,
                ),
                child: RepaintBoundary(child: child),
              ),
            );
          }),
        ),
      );
}
