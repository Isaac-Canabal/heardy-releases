import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../skin_page.dart';
import 'bastidor_strings.dart';
import 'rack_look.dart';

/// Lo que se puede elegir en el mando, en el orden en que gira.
const List<SkinPage> kSelectorPages = [SkinPage.home, SkinPage.nowPlaying, SkinPage.settings, SkinPage.add];

/// Ángulo de cada posición, desde arriba y en el sentido de las agujas.
const Map<SkinPage, double> _angles = {
  SkinPage.home: -62,
  SkinPage.nowPlaying: 62,
  SkinPage.settings: 118,
  SkinPage.add: -118,
};

/// La posición del mando para cualquier sección: las que no están en él se
/// muestran donde se entra a ellas.
SkinPage selectorPage(SkinPage page) => switch (page) {
      SkinPage.explore => SkinPage.add,
      SkinPage.inbox || SkinPage.statistics || SkinPage.library => SkinPage.home,
      _ => page,
    };

/// La posición más cercana a un giro de [degrees].
SkinPage nearestSelectorPage(double degrees) {
  double distance(double a) => ((degrees - a + 540) % 360 - 180).abs();
  return kSelectorPages.reduce((a, b) => distance(_angles[b]!) < distance(_angles[a]!) ? b : a);
}

String selectorLabel(BuildContext context, SkinPage page) => switch (page) {
      SkinPage.home => BastidorStrings.folders,
      SkinPage.nowPlaying => BastidorStrings.panel,
      SkinPage.add => BastidorStrings.add,
      _ => BastidorStrings.settings,
    }
        .of(context);

/// Navegación principal del móvil: el mando giratorio o su versión corredera.
class PageSelector extends StatelessWidget {
  final SkinPage page;
  final ValueChanged<SkinPage> onSelected;
  final int Function(SkinPage page) badgeOf;

  const PageSelector({super.key, required this.page, required this.onSelected, required this.badgeOf});

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final current = selectorPage(page);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: look.selector == RackSelector.rotary
          ? _Rotary(page: current, onSelected: onSelected, badgeOf: _badge)
          : _Slider(page: current, onSelected: onSelected, badgeOf: _badge),
    );
  }

  int _badge(SkinPage p) => switch (p) {
        SkinPage.home => badgeOf(SkinPage.inbox),
        SkinPage.add => badgeOf(SkinPage.add),
        _ => 0,
      };
}

class _Lamp extends StatelessWidget {
  final int count;
  const _Lamp(this.count);
  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(color: p.well, borderRadius: BorderRadius.circular(3)),
      child: Text('$count', style: RackType.digits(p.lamp, size: 12)),
    );
  }
}

class _Rotary extends StatefulWidget {
  final SkinPage page;
  final ValueChanged<SkinPage> onSelected;
  final int Function(SkinPage) badgeOf;
  const _Rotary({required this.page, required this.onSelected, required this.badgeOf});

  @override
  State<_Rotary> createState() => _RotaryState();
}

class _RotaryState extends State<_Rotary> {
  late double _angle = _angles[widget.page]!;
  double? _drag;

  @override
  void didUpdateWidget(_Rotary old) {
    super.didUpdateWidget(old);
    if (old.page != widget.page) _angle = _near(_angles[widget.page]!);
  }

  /// La vuelta más corta desde donde está la aguja.
  double _near(double target) => _angle + ((target - _angle + 540) % 360 - 180);

  void _turn(Offset local, double size) {
    final v = local - Offset(size / 2, size / 2);
    if (v.distance < 10) return;
    setState(() => _drag = math.atan2(v.dx, -v.dy) * 180 / math.pi);
  }

  void _release() {
    final drag = _drag;
    if (drag == null) return;
    final target = nearestSelectorPage(drag);
    setState(() {
      _angle = drag;
      _drag = null;
      _angle = _near(_angles[target]!);
    });
    if (target != widget.page) {
      HapticFeedback.selectionClick();
      widget.onSelected(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final still = MediaQuery.disableAnimationsOf(context);
    const knob = 84.0;
    final next = kSelectorPages[(kSelectorPages.indexOf(widget.page) + 1) % kSelectorPages.length];
    Widget label(SkinPage page, {required bool left}) {
      final on = page == widget.page;
      final badge = widget.badgeOf(page);
      return Semantics(
        selected: on,
        button: true,
        child: InkWell(
          key: Key('bastidor_nav_${page.name}'),
          onTap: () => widget.onSelected(page),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: left ? Alignment.centerLeft : Alignment.centerRight,
            padding: EdgeInsets.only(left: left ? 18 : 30, right: left ? 30 : 18),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!left && badge > 0) _Lamp(badge),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      selectorLabel(context, page),
                      style: on ? RackType.title(p.ink, size: 19) : RackType.row(p.ink2, size: 18),
                    ),
                  ),
                ),
                if (left && badge > 0) _Lamp(badge),
              ],
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 104,
      child: Stack(children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _LeaderPainter(widget.page, p.ink2, p.needle == p.signal ? p.signal : p.lamp),
          ),
        ),
        Row(children: [
          Expanded(
            child: Column(children: [
              Expanded(child: label(SkinPage.home, left: true)),
              Expanded(child: label(SkinPage.add, left: true)),
            ]),
          ),
          Semantics(
            button: true,
            label: BastidorStrings.turnTo.of(context, {'page': selectorLabel(context, next)}),
            child: GestureDetector(
              key: const Key('bastidor_knob'),
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onSelected(next),
              onPanUpdate: (d) => _turn(d.localPosition, knob),
              onPanEnd: (_) => _release(),
              onPanCancel: _release,
              child: AnimatedRotation(
                turns: (_drag ?? _angle) / 360,
                duration: Duration(milliseconds: still || _drag != null ? 0 : 220),
                curve: Curves.easeOutCubic,
                child: RepaintBoundary(
                  child: CustomPaint(size: const Size.square(knob), painter: _KnobPainter(p)),
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(children: [
              Expanded(child: label(SkinPage.nowPlaying, left: false)),
              Expanded(child: label(SkinPage.settings, left: false)),
            ]),
          ),
        ]),
      ]),
    );
  }
}

class _KnobPainter extends CustomPainter {
  final RackPaint p;
  const _KnobPainter(this.p);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final u = size.width / 100;
    final body = p.dark || p.well.computeLuminance() < .2 ? p.well : p.ink;
    canvas.drawCircle(c, 49 * u, Paint()..color = body);
    final notch = Paint()
      ..color = p.plate.withValues(alpha: .45)
      ..strokeWidth = 2.6 * u;
    for (var i = 0; i < 24; i++) {
      final a = i * math.pi / 12;
      final d = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(c + d * 47 * u, c + d * 39 * u, notch);
    }
    canvas.drawCircle(c, 35 * u, Paint()..color = p.key);
    canvas.drawCircle(
        c,
        34.2 * u,
        Paint()
          ..color = p.keyLip
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * u);
    canvas.drawRect(Rect.fromLTWH(46 * u, 1 * u, 8 * u, 47 * u), Paint()..color = p.needle);
  }

  @override
  bool shouldRepaint(_KnobPainter old) => old.p != p;
}

/// Las líneas que unen el mando con cada rótulo.
class _LeaderPainter extends CustomPainter {
  final SkinPage page;
  final Color idle, active;
  const _LeaderPainter(this.page, this.idle, this.active);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2, cy = size.height / 2;
    for (final target in kSelectorPages) {
      final left = target == SkinPage.home || target == SkinPage.add;
      final up = target == SkinPage.home || target == SkinPage.nowPlaying;
      final sx = left ? -1.0 : 1.0, sy = up ? -1.0 : 1.0;
      final path = Path()
        ..moveTo(cx + sx * 66, cy + sy * 24)
        ..lineTo(cx + sx * 48, cy + sy * 24)
        ..lineTo(cx + sx * 40, cy + sy * 18);
      final on = target == page;
      canvas.drawPath(
          path,
          Paint()
            ..color = on ? active : idle
            ..style = PaintingStyle.stroke
            ..strokeWidth = on ? 4 : 1.5);
    }
  }

  @override
  bool shouldRepaint(_LeaderPainter old) => old.page != page || old.idle != idle || old.active != active;
}

class _Slider extends StatelessWidget {
  final SkinPage page;
  final ValueChanged<SkinPage> onSelected;
  final int Function(SkinPage) badgeOf;
  const _Slider({required this.page, required this.onSelected, required this.badgeOf});

  static const _order = [SkinPage.home, SkinPage.nowPlaying, SkinPage.add, SkinPage.settings];

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final p = look.paint;
    final still = MediaQuery.disableAnimationsOf(context);
    final index = _order.indexOf(page);
    return Padding(
      padding: EdgeInsets.fromLTRB(look.margin, 8, look.margin, 10),
      child: ColoredBox(
        color: p.well,
        child: SizedBox(
          height: 56,
          child: LayoutBuilder(builder: (context, box) {
            final slot = box.maxWidth / _order.length;
            void pick(double x) {
              final target = _order[(x ~/ slot).clamp(0, _order.length - 1)];
              if (target != page) onSelected(target);
            }

            return GestureDetector(
              onHorizontalDragUpdate: (d) => pick(d.localPosition.dx),
              child: Stack(children: [
                AnimatedPositioned(
                  duration: Duration(milliseconds: still ? 0 : 200),
                  curve: Curves.easeOutCubic,
                  left: slot * index + 4,
                  top: 4,
                  bottom: 4,
                  width: slot - 8,
                  child: ColoredBox(color: p.signal),
                ),
                Row(children: [
                  for (final target in _order)
                    Expanded(
                      child: Semantics(
                        selected: target == page,
                        button: true,
                        child: InkWell(
                          key: Key('bastidor_nav_${target.name}'),
                          onTap: () => onSelected(target),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    selectorLabel(context, target),
                                    style: RackType.row(target == page ? p.onSignal : p.wellInk, size: 16),
                                  ),
                                ),
                              ),
                              if (badgeOf(target) > 0 && target != page) _Lamp(badgeOf(target)),
                            ]),
                          ),
                        ),
                      ),
                    ),
                ]),
              ]),
            );
          }),
        ),
      ),
    );
  }
}
