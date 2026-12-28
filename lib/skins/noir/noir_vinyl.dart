import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../services/stream_queue_logic.dart';
import '../../theme/app_theme.dart';
import 'noir_art.dart';
import 'noir_style.dart';

/// El tocadiscos se dibuja en una caja de 341 (el tamaño de la maqueta).
const double _box = 341;
const _pivot = Offset(340, 33);
const _tip = Offset(261, 243);
const _center = Offset(_box / 2, _box / 2);

/// Lo que se levanta el brazo en pausa, en grados.
const double noirArmLift = 3.2;

double _tipRadius(double degrees) {
  final r = degrees * math.pi / 180;
  final v = _tip - _pivot;
  final turned = Offset(v.dx * math.cos(r) - v.dy * math.sin(r), v.dx * math.sin(r) + v.dy * math.cos(r));
  return (_pivot + turned - _center).distance;
}

/// Giro del brazo, en grados, para que la aguja esté en el surco que toca:
/// empieza en el borde y termina junto a la etiqueta.
double noirArmAngle(double progress) {
  final p = progress.isFinite ? progress.clamp(0.0, 1.0) : 0.0;
  final target = 141 - 36 * p;
  var a = -30.0, b = 30.0;
  for (var i = 0; i < 24; i++) {
    final m = (a + b) / 2;
    if (_tipRadius(m) > target) {
      a = m;
    } else {
      b = m;
    }
  }
  return (a + b) / 2;
}

/// Vinilo con la portada en la etiqueta. Gira mientras suena, frena al pausar y
/// se queda quieto con movimiento reducido o fuera de la vista (`TickerMode`).
class NoirTurntable extends StatelessWidget {
  final MediaItem item;
  final bool playing;

  /// 0..1 de la canción.
  final ValueListenable<double> progress;
  final double size;
  const NoirTurntable(
      {super.key, required this.item, required this.playing, required this.progress, required this.size});

  @override
  Widget build(BuildContext context) {
    final look = NoirLook.of(context);
    final cover = NoirCover(
      path: item.extras?['artPath'] as String?,
      url: remoteArtUrlFor(item.extras?['artPath'] as String? ?? '', item.artUri),
      seed: item.id,
      size: size * (look.player == NoirPlayerStyle.vinilo ? .59 : 1),
      radius: 0,
    );
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (look.glow)
              Positioned(
                left: -size * .124,
                top: -size * .124,
                width: size * 1.248,
                height: size * 1.248,
                child: const NoirArt('halo', opacity: .6),
              ),
            if (look.player == NoirPlayerStyle.portada)
              Container(
                width: size,
                height: size,
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppTheme.primaryLight.withValues(alpha: .7), width: 1.4),
                ),
                child: ClipRRect(borderRadius: BorderRadius.circular(18), child: cover),
              )
            else ...[
              RepaintBoundary(
                child: _Spin(
                  spinning: playing,
                  child: Stack(alignment: Alignment.center, children: [
                    NoirArt('disco', width: size * .952, height: size * .952, cacheWidth: 900),
                    ClipOval(child: SizedBox.square(dimension: size * .59, child: cover)),
                    Container(
                      width: size * .59,
                      height: size * .59,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xCC0A0607), width: size * .006),
                      ),
                    ),
                    Container(
                      width: size * .045,
                      height: size * .045,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: NoirColors.ground,
                        border: Border.all(color: const Color(0xFF6C6061), width: 1),
                      ),
                    ),
                  ]),
                ),
              ),
              // El reflejo de la luz no gira con el disco.
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(child: CustomPaint(painter: _SheenPainter(AppTheme.primaryLight, look.glow))),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: _Arm(progress: progress, playing: playing, accent: AppTheme.primaryLight),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Spin extends StatefulWidget {
  final bool spinning;
  final Widget child;
  const _Spin({required this.spinning, required this.child});

  @override
  State<_Spin> createState() => _SpinState();
}

class _SpinState extends State<_Spin> with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _turns = ValueNotifier(0);
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _speed = 0;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = noirReducedMotion(context);
    _update();
  }

  @override
  void didUpdateWidget(_Spin old) {
    super.didUpdateWidget(old);
    _update();
  }

  void _update() {
    if (_still) {
      _ticker.stop();
      _speed = 0;
    } else if (widget.spinning && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = math.min((elapsed - _last).inMicroseconds / 1e6, .1);
    _last = elapsed;
    final target = widget.spinning ? 1.0 : 0.0;
    _speed += (target - _speed) * (1 - math.exp(-dt / .22));
    if (!widget.spinning && _speed < .01) {
      _speed = 0;
      _ticker.stop();
      return;
    }
    // Una vuelta cada siete segundos: más lento que un disco real, pero se
    // puede reconocer la portada.
    _turns.value = (_turns.value + dt * _speed / 7) % 1;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _turns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
        valueListenable: _turns,
        child: RepaintBoundary(child: widget.child),
        builder: (_, turns, child) => Transform.rotate(angle: turns * 2 * math.pi, child: child),
      );
}

class _SheenPainter extends CustomPainter {
  final Color accent;
  final bool glow;
  const _SheenPainter(this.accent, this.glow);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width * .476;
    final rect = Rect.fromCircle(center: c, radius: r);
    // Dos abanicos de luz sobre los surcos, sin tocar la etiqueta.
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(rect)
        ..addOval(Rect.fromCircle(center: c, radius: size.width * .295)),
      Paint()
        ..shader = const SweepGradient(
          colors: [
            Color(0x00FFFFFF), Color(0x1FFFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF), //
            Color(0x17FFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF),
          ],
          stops: [.08, .14, .21, .56, .63, .7, 1],
        ).createShader(rect),
    );
    // Aro iluminado, más fuerte abajo a la derecha.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * .006
      ..shader = SweepGradient(
        colors: [accent, accent.withValues(alpha: .25), accent.withValues(alpha: .7), accent.withValues(alpha: .2), accent],
        stops: const [.1, .35, .55, .8, 1],
      ).createShader(rect);
    final outer = size.width * .49;
    if (glow) {
      canvas.drawCircle(
        c,
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * .02
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * .02)
          ..shader = ring.shader,
      );
    }
    canvas.drawCircle(c, outer, ring);
    if (glow) {
      final spark = Offset(size.width * .845, size.height * .845);
      canvas.drawCircle(
        spark,
        size.width * .05,
        Paint()
          ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: .85), accent.withValues(alpha: .5), accent.withValues(alpha: 0)], stops: const [0, .22, 1])
              .createShader(Rect.fromCircle(center: spark, radius: size.width * .05)),
      );
    }
  }

  @override
  bool shouldRepaint(_SheenPainter old) => old.accent != accent || old.glow != glow;
}

class _Arm extends StatefulWidget {
  final ValueListenable<double> progress;
  final bool playing;
  final Color accent;
  const _Arm({required this.progress, required this.playing, required this.accent});

  @override
  State<_Arm> createState() => _ArmState();
}

class _ArmState extends State<_Arm> with SingleTickerProviderStateMixin {
  // 1 = aguja apoyada.
  late final AnimationController _down =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: widget.playing ? 1 : 0);
  final ValueNotifier<double> _angle = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    widget.progress.addListener(_move);
    _move();
  }

  void _move() {
    // Pasos de 1/600 de canción: entre dos no se notaría la diferencia.
    _angle.value = noirArmAngle((widget.progress.value * 600).roundToDouble() / 600);
  }

  @override
  void didUpdateWidget(_Arm old) {
    super.didUpdateWidget(old);
    if (old.progress != widget.progress) {
      old.progress.removeListener(_move);
      widget.progress.addListener(_move);
      _move();
    }
    if (old.playing != widget.playing) {
      if (noirReducedMotion(context)) {
        _down.value = widget.playing ? 1 : 0;
      } else {
        _down.animateTo(widget.playing ? 1 : 0, curve: kNoirOut);
      }
    }
  }

  @override
  void dispose() {
    widget.progress.removeListener(_move);
    _down.dispose();
    _angle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.infinite, painter: _ArmPainter(_angle, _down, widget.accent));
}

class _ArmPainter extends CustomPainter {
  final ValueNotifier<double> angle;
  final Animation<double> down;
  final Color accent;
  _ArmPainter(this.angle, this.down, this.accent) : super(repaint: Listenable.merge([angle, down]));

  static final Path _tube = Path()
    ..moveTo(340, 33)
    ..lineTo(311, 180)
    ..quadraticBezierTo(307, 198, 294, 209)
    ..lineTo(278, 224);

  static Paint _stroke(int color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..color = Color(color)
    ..strokeWidth = width;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _box);
    final lift = 1 - down.value;
    canvas.save();
    canvas.translate(4 + 5 * lift, 6 + 7 * lift);
    _turn(canvas, lift);
    final shadow = _stroke(0x8C000000, 8)..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 + 2 * lift);
    canvas.drawPath(_tube, shadow);
    _head(canvas, shadow..style = PaintingStyle.fill);
    canvas.restore();

    // Base fija bajo el eje.
    canvas.drawCircle(_pivot, 19, Paint()..color = const Color(0xFF070506));
    canvas.drawCircle(_pivot, 19, _stroke(0xFF463C3D, 1.2));

    canvas.save();
    _turn(canvas, lift);
    canvas.drawLine(const Offset(341, 26), const Offset(346, 0), _stroke(0xFF4D4445, 7));
    canvas.drawLine(const Offset(344.5, 6), const Offset(350, -22), _stroke(0xFF181213, 19)..strokeCap = StrokeCap.butt);
    canvas.drawLine(const Offset(340.5, 4), const Offset(346, -22), _stroke(0xFF6D6162, 2.2));
    canvas.drawLine(const Offset(349, 7), const Offset(354.5, -21), _stroke(0xFF000000, 1.2)..color = accent.withValues(alpha: .5));
    canvas.drawPath(_tube, _stroke(0xFF120D0E, 7.6));
    canvas.drawPath(_tube, _stroke(0xFFA89B9C, 4.8));
    canvas.save();
    canvas.translate(-1.2, -.4);
    canvas.drawPath(_tube, _stroke(0xFFFFF4F2, 1.4));
    canvas.restore();
    canvas.save();
    canvas.translate(1.9, .7);
    canvas.drawPath(_tube, _stroke(0xFF000000, 1)..color = accent.withValues(alpha: .8));
    canvas.restore();
    _head(canvas, null);
    canvas.restore();

    canvas.drawCircle(
      _pivot,
      14,
      Paint()
        ..shader = const RadialGradient(center: Alignment(-.4, -.5), colors: [Color(0xFF6A5E5F), Color(0xFF1D1718)])
            .createShader(Rect.fromCircle(center: _pivot, radius: 14)),
    );
    canvas.drawCircle(_pivot, 5.5, Paint()..color = const Color(0xFF0A0708));
    canvas.drawCircle(_pivot, 5.5, _stroke(0xFF6C6061, 1));
    canvas.drawArc(Rect.fromCircle(center: _pivot, radius: 16.5), .4, 1.5, false, _stroke(0xFF000000, 1.4)..color = accent);
  }

  void _turn(Canvas canvas, double lift) {
    canvas.translate(_pivot.dx, _pivot.dy);
    canvas.rotate((angle.value - noirArmLift * lift) * math.pi / 180);
    canvas.translate(-_pivot.dx, -_pivot.dy);
  }

  void _head(Canvas canvas, Paint? shadow) {
    canvas.save();
    canvas.translate(279, 223);
    canvas.rotate(43 * math.pi / 180);
    final shell = RRect.fromRectAndRadius(const Rect.fromLTWH(-8.5, -6, 17, 27), const Radius.circular(2.5));
    if (shadow != null) {
      canvas.drawRRect(shell, shadow);
    } else {
      canvas.drawRRect(shell, Paint()..color = const Color(0xFF1D1718));
      canvas.drawRRect(shell, _stroke(0xFF6B5E5F, 1));
      canvas.drawLine(const Offset(-5.5, -3), const Offset(-5.5, 17), _stroke(0xFF9A8C8D, 1.2));
      canvas.drawLine(const Offset(8.5, 10), const Offset(17, 17), _stroke(0xFFCFC2C1, 2.2));
      canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-7.5, 18, 15, 9), const Radius.circular(1.5)), Paint()..color = accent);
      canvas.drawRect(const Rect.fromLTWH(-7.5, 24.5, 15, 2.2), Paint()..color = const Color(0xD9FFFFFF));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArmPainter old) => old.angle != angle || old.down != down || old.accent != accent;
}
