import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import 'noir_style.dart';

/// Tope del eje: el primer valor redondo que cubre el máximo, en segundos.
int noirAxisTop(int maxSeconds) {
  const minutes = [10, 20, 30, 60, 90, 120, 180, 240, 300, 360, 480, 600, 900, 1200, 1800, 2400];
  for (final m in minutes) {
    if (maxSeconds <= m * 60) return m * 60;
  }
  return (maxSeconds / 36000).ceil() * 36000;
}

/// «45 min» o «3 h», para el eje.
String noirAxisLabel(int seconds) {
  final minutes = seconds ~/ 60;
  if (minutes < 60) return '$minutes min';
  return minutes % 60 == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h ${minutes % 60}';
}

/// Sector (0..24) bajo un punto del reloj; medianoche arriba. null en el centro
/// o fuera.
int? noirDialHour(Offset point, Size size) {
  final v = point - size.center(Offset.zero);
  final r = v.distance / (size.shortestSide / 2);
  if (r < .3 || r > 1.12) return null;
  final turn = (math.atan2(v.dy, v.dx) + math.pi / 2) / (2 * math.pi);
  return ((turn % 1) * 24).floor() % 24;
}

/// Toque, arrastre y flechas del teclado para elegir un valor de una gráfica.
class _Pick extends StatefulWidget {
  final int count;
  final int? selected;
  final ValueChanged<int?> onSelect;
  final int? Function(Offset local, Size size) hit;
  final String label;

  /// Lo que se lee de cada valor.
  final String Function(int index) describe;
  final bool drag;
  final Widget child;
  const _Pick({
    required this.count,
    required this.selected,
    required this.onSelect,
    required this.hit,
    required this.label,
    required this.describe,
    this.drag = true,
    required this.child,
  });

  @override
  State<_Pick> createState() => _PickState();
}

class _PickState extends State<_Pick> {
  bool _focused = false;

  void _at(Offset local) {
    final box = context.findRenderObject()! as RenderBox;
    final i = widget.hit(local, box.size);
    if (i != null && i != widget.selected) widget.onSelect(i);
  }

  int _beside(int by) => ((widget.selected ?? (by > 0 ? -1 : widget.count)) + by).clamp(0, widget.count - 1);

  void _step(int by) => widget.onSelect(_beside(by));

  @override
  Widget build(BuildContext context) => Semantics(
        label: widget.label,
        value: widget.selected == null ? '' : widget.describe(widget.selected!),
        increasedValue: widget.describe(_beside(1)),
        decreasedValue: widget.describe(_beside(-1)),
        onIncrease: () => _step(1),
        onDecrease: () => _step(-1),
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          onShowFocusHighlight: (v) => setState(() => _focused = v),
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.arrowRight): _StepIntent(1),
            SingleActivator(LogicalKeyboardKey.arrowLeft): _StepIntent(-1),
          },
          actions: {
            _StepIntent: CallbackAction<_StepIntent>(onInvoke: (i) {
              _step(i.by);
              return null;
            }),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _at(d.localPosition),
            onHorizontalDragUpdate: widget.drag ? (d) => _at(d.localPosition) : null,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _focused ? AppTheme.primaryLight : Colors.transparent, width: 1.5)),
              child: ExcludeSemantics(child: widget.child),
            ),
          ),
        ),
      );
}

class _StepIntent extends Intent {
  final int by;
  const _StepIntent(this.by);
}

TextPainter _text(String text, double size, Color color, {FontWeight weight = FontWeight.w400}) => TextPainter(
      text: TextSpan(
          text: text, style: TextStyle(fontFamily: kNoirSans, fontSize: size, color: color, fontWeight: weight)),
      textDirection: TextDirection.ltr,
    )..layout();

/// Barras de horas o de días de la semana.
class NoirBars extends StatelessWidget {
  final List<int> seconds;

  /// Etiqueta bajo cada barra; vacía si no lleva.
  final List<String> labels;
  final int? selected;
  final ValueChanged<int?> onSelect;
  final String label;
  final String Function(int index) describe;
  const NoirBars(
      {super.key,
      required this.seconds,
      required this.labels,
      required this.selected,
      required this.onSelect,
      required this.label,
      required this.describe});

  static const double _left = 4, _right = 44;

  @override
  Widget build(BuildContext context) => _Pick(
        count: seconds.length,
        selected: selected,
        onSelect: onSelect,
        label: label,
        describe: describe,
        hit: (p, size) {
          final slot = (size.width - _left - _right) / seconds.length;
          return ((p.dx - _left) / slot).floor().clamp(0, seconds.length - 1);
        },
        child: TweenAnimationBuilder<double>(
          key: ValueKey(Object.hashAll(seconds)),
          tween: Tween(begin: noirReducedMotion(context) ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 420),
          curve: kNoirOut,
          builder: (_, grow, __) => CustomPaint(
            size: const Size(double.infinity, 176),
            painter: _BarsPainter(seconds, labels, selected, grow, AppTheme.primaryLight, AppColors.onSurface),
          ),
        ),
      );
}

class _BarsPainter extends CustomPainter {
  final List<int> seconds;
  final List<String> labels;
  final int? selected;
  final double grow;
  final Color accent;
  final Color ink;
  const _BarsPainter(this.seconds, this.labels, this.selected, this.grow, this.accent, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    const top = 10.0, bottom = 26.0;
    final base = size.height - bottom;
    final height = base - top;
    final axis = noirAxisTop(seconds.fold(0, math.max));
    final line = Paint()..color = const Color(0x1CFFFFFF);
    for (final (f, text) in [(1.0, noirAxisLabel(axis)), (.5, noirAxisLabel(axis ~/ 2)), (0.0, '')]) {
      final y = base - height * f;
      canvas.drawLine(Offset(0, y), Offset(size.width - 40, y), line);
      final t = _text(text, 11, NoirColors.soft);
      t.paint(canvas, Offset(size.width - t.width, y - t.height / 2));
    }
    final slot = (size.width - NoirBars._left - NoirBars._right) / seconds.length;
    final width = math.min(slot * .62, 26.0);
    for (var i = 0; i < seconds.length; i++) {
      final x = NoirBars._left + slot * (i + .5);
      final on = i == selected;
      final h = seconds[i] == 0 ? 2.0 : math.max(3.0, height * seconds[i] / axis * grow);
      canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(x - width / 2, base - h, width, h),
            topLeft: Radius.circular(math.min(4, h / 2)), topRight: Radius.circular(math.min(4, h / 2))),
        Paint()..color = seconds[i] == 0 ? const Color(0x24FFFFFF) : (on ? accent : accent.withValues(alpha: .55)),
      );
      if (on) canvas.drawCircle(Offset(x, base + 4), 1.8, Paint()..color = accent);
      if (labels[i].isNotEmpty) {
        final t = _text(labels[i], 12, on ? ink : NoirColors.soft, weight: on ? FontWeight.w600 : FontWeight.w400);
        t.paint(canvas, Offset((x - t.width / 2).clamp(0, size.width - t.width), base + 9));
      }
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.selected != selected || old.grow != grow || old.accent != accent || old.seconds != seconds;
}

/// El mes como calendario: el tamaño del círculo es lo escuchado ese día.
class NoirCalendar extends StatelessWidget {
  final List<int> seconds;

  /// Día de la semana del día 1 (0 = lunes).
  final int offset;

  /// Días que aún no han llegado.
  final int elapsed;
  final List<String> weekdays;
  final int? selected;
  final ValueChanged<int?> onSelect;
  final String Function(int index) dayLabel;
  const NoirCalendar(
      {super.key,
      required this.seconds,
      required this.offset,
      required this.elapsed,
      required this.weekdays,
      required this.selected,
      required this.onSelect,
      required this.dayLabel});

  @override
  Widget build(BuildContext context) {
    final max = math.max(1, seconds.fold(0, math.max));
    final cells = ((offset + seconds.length) / 7).ceil() * 7;
    return Column(children: [
      Row(children: [
        for (final d in weekdays)
          Expanded(
              child: Center(
                  child: Text(d, textScaler: TextScaler.noScaling, style: noirSans(12, color: NoirColors.faint)))),
      ]),
      const SizedBox(height: 4),
      for (var row = 0; row < cells ~/ 7; row++)
        Row(children: [
          for (var column = 0; column < 7; column++) Expanded(child: _day(row * 7 + column - offset, max)),
        ]),
    ]);
  }

  Widget _day(int i, int max) {
    if (i < 0 || i >= seconds.length) return const SizedBox(height: 46);
    final on = i == selected;
    final future = i >= elapsed;
    final value = seconds[i];
    final size = value == 0 ? 0.0 : 11 + 29 * math.sqrt(value / max);
    return Semantics(
      button: !future,
      selected: on,
      label: dayLabel(i),
      excludeSemantics: true,
      onTap: future ? null : () => onSelect(i),
      child: InkResponse(
        onTap: future ? null : () => onSelect(i),
        radius: 23,
        child: SizedBox(
          height: 46,
          child: Stack(alignment: Alignment.center, children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                  shape: BoxShape.circle, color: on ? AppTheme.primary : AppTheme.primaryLight.withValues(alpha: .34)),
            ),
            if (on)
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, border: Border.all(color: AppColors.onSurface, width: 1.5)),
              ),
            Text('${i + 1}',
                textScaler: TextScaler.noScaling,
                style: noirSans(12.5,
                    weight: on ? FontWeight.w600 : FontWeight.w400,
                    color: on && size > 24
                        ? AppColors.onPrimary
                        : future
                            ? NoirColors.faint.withValues(alpha: .6)
                            : AppColors.onSurface)),
          ]),
        ),
      ),
    );
  }
}

/// Las 24 horas en un reloj con la medianoche arriba.
class NoirDial extends StatelessWidget {
  final List<int> hours;
  final int? selected;
  final ValueChanged<int?> onSelect;
  final String label;
  final String Function(int index) describe;
  final String value;
  final String caption;
  const NoirDial(
      {super.key,
      required this.hours,
      required this.selected,
      required this.onSelect,
      required this.label,
      required this.describe,
      required this.value,
      required this.caption});

  @override
  Widget build(BuildContext context) => Center(
        child: SizedBox.square(
          dimension: 300,
          child: _Pick(
            count: 24,
            selected: selected,
            onSelect: onSelect,
            hit: noirDialHour,
            drag: false,
            label: label,
            describe: describe,
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(
                child: CustomPaint(painter: _DialPainter(hours, selected, AppTheme.primaryLight, AppColors.onSurface)),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text(value, textScaler: TextScaler.noScaling, style: noirSerif(22)),
                const SizedBox(height: 4),
                Text(caption, textScaler: TextScaler.noScaling, style: noirSans(12, color: NoirColors.soft)),
              ]),
            ]),
          ),
        ),
      );
}

class _DialPainter extends CustomPainter {
  final List<int> hours;
  final int? selected;
  final Color accent;
  final Color ink;
  const _DialPainter(this.hours, this.selected, this.accent, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 300);
    const c = Offset(150, 150);
    const inner = 62.0, outer = 120.0;
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x12FFFFFF);
    for (final r in const [inner, 91.0, outer]) {
      canvas.drawCircle(c, r, groove);
    }
    final max = math.max(1, hours.fold(0, math.max));
    const step = 2 * math.pi / 24;
    for (var h = 0; h < 24; h++) {
      final start = -math.pi / 2 + h * step + step * .09;
      final r = hours[h] == 0 ? inner + 2 : inner + 5 + (outer - inner - 5) * hours[h] / max;
      final on = h == selected;
      canvas.drawPath(
        Path()
          ..arcTo(Rect.fromCircle(center: c, radius: r), start, step * .82, true)
          ..arcTo(Rect.fromCircle(center: c, radius: inner), start + step * .82, -step * .82, false)
          ..close(),
        Paint()..color = hours[h] == 0 ? const Color(0x24FFFFFF) : (on ? accent : accent.withValues(alpha: .55)),
      );
      if (on) {
        final a = -math.pi / 2 + (h + .5) * step;
        canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * (outer + 6), 2, Paint()..color = ink);
      }
    }
    for (final (h, text) in const [(0, '0 h'), (6, '6'), (12, '12'), (18, '18')]) {
      final a = -math.pi / 2 + h * step;
      final t = _text(text, 12, NoirColors.soft);
      t.paint(canvas, c + Offset(math.cos(a), math.sin(a)) * 138 - Offset(t.width / 2, t.height / 2));
    }
  }

  @override
  bool shouldRepaint(_DialPainter old) => old.selected != selected || old.accent != accent || old.hours != hours;
}
