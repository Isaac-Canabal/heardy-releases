import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'gota_palette.dart';
import 'gota_path.dart';

/// Lo que Gota puede estar haciendo.
enum GotaPose {
  /// Terminó una descarga: baila con los audífonos puestos.
  dance,

  /// Vaso de tinta que se llena con la descarga.
  vessel,

  /// No hay nada: un charco contento.
  puddle,

  /// Días seguidos, con el número en la barriga.
  streak,

  /// Asoma en la superficie de la tinta.
  float,
}

enum GotaFace { happy, asleep, looking }

const _standing =
    'M82 -4C77 8 78 17 87 27C102 39 110 58 110 80C110 111 88 130 60 130C32 130 10 111 10 80C10 48 34 31 55 24C69 19 77 11 82 -4Z';
const _puddle =
    'M4 125C2 113 23 115 32 110C40 93 80 92 88 110C97 115 118 113 116 125C114 133 6 133 4 125Z';
const _tall =
    'M80 -10C75 2 76 9 85 19C102 32 109 54 109 78C109 111 88 131 60 131C32 131 11 111 11 78C11 42 33 24 54 16C68 11 75 4 80 -10Z';
const _floating =
    'M-30 100C-8 98 6 93 10 76C14 48 34 31 55 24C69 19 77 11 82 -4C77 8 78 17 87 27C102 39 108 56 111 76C114 93 128 98 150 100Z';
const _splashes =
    'M20 20C20 28 8 30 8 20C8 13 14 8 17 2C18 9 20 13 20 20ZM112 26C112 33 102 34 102 26C102 20 107 16 109 11C110 17 112 20 112 26Z';

/// Los ojos, centrados en el origen. Es lo único que una gota necesita.
void paintGotaFace(Canvas canvas, GotaFace face, Color eye, Color pupil, {double scale = 1, Offset look = Offset.zero}) {
  canvas.save();
  canvas.scale(scale);
  if (face == GotaFace.looking) {
    for (final x in const [-14.0, 14.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, 0), width: 17.2, height: 22), Paint()..color = eye);
      canvas.drawOval(
          Rect.fromCenter(center: Offset(x, 0) + look, width: 9.2, height: 12.8), Paint()..color = pupil);
    }
  } else {
    final arc = gotaPath(face == GotaFace.happy ? 'M-7 4C-6 -6 6 -6 7 4' : 'M-7 0C-5 6 5 6 7 0');
    final paint = Paint()
      ..color = eye
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.6
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawPath(arc.shift(const Offset(-14, 0)), paint)
      ..drawPath(arc.shift(const Offset(14, 0)), paint);
  }
  canvas.restore();
}

void paintGotaHeadphones(Canvas canvas, double left, double right, double y, double height, Color color) {
  final band = Path()
    ..moveTo(left, y)
    ..cubicTo(left + 2, y - height, right - 2, y - height, right, y);
  canvas.drawPath(
    band,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round,
  );
  for (final x in [left - 9, right - 7]) {
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y - 6, 16, 30), const Radius.circular(8)),
        Paint()..color = color);
  }
}

/// Reloj de una animación de ida y vuelta que sólo corre cuando hace falta: ni
/// en pausa, ni oculta (`TickerMode`), ni con las animaciones reducidas.
class GotaLoop extends StatefulWidget {
  final bool running;
  final Duration period;
  final bool reverse;
  final Widget Function(BuildContext context, Animation<double> animation) builder;

  const GotaLoop({
    super.key,
    required this.running,
    required this.period,
    this.reverse = true,
    required this.builder,
  });

  @override
  State<GotaLoop> createState() => _GotaLoopState();
}

class _GotaLoopState extends State<GotaLoop> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.period, value: 0.5);
  }

  void _sync() {
    final run = widget.running && !MediaQuery.disableAnimationsOf(context);
    if (run == _controller.isAnimating) return;
    run ? _controller.repeat(reverse: widget.reverse) : _controller.animateTo(0.5, duration: const Duration(milliseconds: 200));
    if (!run && MediaQuery.disableAnimationsOf(context)) _controller.value = 0.5;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(GotaLoop old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}

/// Gota de cuerpo entero. Es decorativa: el estado que cuenta lo dice el texto
/// de al lado, así que no aparece en la semántica.
class GotaCharacter extends StatelessWidget {
  final GotaPose pose;
  final double width;

  /// Nivel del vaso, 0..1.
  final double level;
  final Offset look;
  final int number;

  /// Con música: audífonos y ojos abiertos en [GotaPose.float].
  final bool playing;

  const GotaCharacter(
    this.pose, {
    super.key,
    required this.width,
    this.level = 0,
    this.look = const Offset(-3, -2),
    this.number = 0,
    this.playing = false,
  });

  static double heightFor(GotaPose pose, double width) =>
      pose == GotaPose.float ? width * 112 / 180 : width * 154 / 136;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final size = Size(width, heightFor(pose, width));
    if (pose == GotaPose.dance) {
      return ExcludeSemantics(
        child: RepaintBoundary(
          child: GotaLoop(
            running: true,
            period: const Duration(milliseconds: 620),
            builder: (_, a) => CustomPaint(size: size, painter: _CharacterPainter(this, tones, a)),
          ),
        ),
      );
    }
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: level),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          builder: (_, value, __) => CustomPaint(
            size: size,
            painter: _CharacterPainter(this, tones, null, level: value),
          ),
        ),
      ),
    );
  }
}

class _CharacterPainter extends CustomPainter {
  _CharacterPainter(this.gota, this.tones, this.sway, {this.level = 0}) : super(repaint: sway);

  final GotaCharacter gota;
  final GotaTones tones;
  final Animation<double>? sway;
  final double level;

  void _feet(Canvas canvas, Paint paint) {
    for (final x in const [42.0, 78.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, 130), width: 26, height: 15), paint);
    }
  }

  void _face(Canvas canvas, Offset at, GotaFace face,
      {double scale = 1, Offset look = Offset.zero, Color? eye, Color? pupil}) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    paintGotaFace(canvas, face, eye ?? tones.eye, pupil ?? tones.ink, scale: scale, look: look);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = tones.ink;
    if (gota.pose == GotaPose.float) {
      canvas.scale(size.width / 180);
      canvas.translate(30, 12);
      canvas.drawPath(gotaPath(_floating), ink);
      if (gota.playing) paintGotaHeadphones(canvas, 11, 110, 66, 58, tones.accent);
      _face(canvas, const Offset(60, 72), gota.playing ? GotaFace.looking : GotaFace.asleep,
          scale: .95, look: const Offset(0, -3));
      return;
    }
    canvas.scale(size.width / 136);
    canvas.translate(8, 14);
    switch (gota.pose) {
      case GotaPose.dance:
        _feet(canvas, ink);
        canvas.save();
        canvas.translate(60, 130);
        canvas.rotate((sway!.value - .5) * 5 * math.pi / 180);
        canvas.translate(-60, -130);
        canvas.drawPath(gotaPath(_standing), ink);
        paintGotaHeadphones(canvas, 10, 110, 76, 70, tones.accent);
        _face(canvas, const Offset(60, 86), GotaFace.happy, scale: 1.15);
        canvas.restore();
      case GotaPose.puddle:
        canvas.drawPath(gotaPath(_puddle), ink);
        _face(canvas, const Offset(60, 114), GotaFace.happy, scale: .8);
      case GotaPose.streak:
        _feet(canvas, ink);
        canvas.drawPath(gotaPath(_splashes), ink);
        canvas.drawPath(gotaPath(_tall), ink);
        _face(canvas, const Offset(60, 58), GotaFace.looking, scale: .82, look: const Offset(0, -2.5));
        final text = TextPainter(
          text: TextSpan(text: '${gota.number}', style: GotaType.title(gota.number > 99 ? 30 : 40, tones.eye)),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(canvas, Offset(60 - text.width / 2, 99 - text.height / 2));
        text.dispose();
      case GotaPose.vessel:
        final body = gotaPath(_standing);
        final outline = Paint()
          ..color = tones.text
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4;
        _feet(canvas, Paint()..color = tones.paper);
        _feet(canvas, outline);
        canvas.drawPath(body, Paint()..color = tones.paper);
        _face(canvas, const Offset(60, 84), GotaFace.looking, look: gota.look, eye: tones.text, pupil: tones.paper);
        canvas.save();
        canvas.clipPath(body);
        canvas.clipRect(Rect.fromLTRB(-10, 132 - 127 * level.clamp(0.0, 1.0), 130, 150));
        canvas.drawPath(body, ink);
        _face(canvas, const Offset(60, 84), GotaFace.looking, look: gota.look);
        canvas.restore();
        canvas.drawPath(body, outline);
      case GotaPose.float:
        break;
    }
  }

  @override
  bool shouldRepaint(_CharacterPainter old) =>
      old.tones != tones ||
      old.level != level ||
      old.sway != sway ||
      old.gota.pose != gota.pose ||
      old.gota.playing != gota.playing ||
      old.gota.number != gota.number ||
      old.gota.look != gota.look;
}

/// El borde inferior de la cabecera de Inicio, con Gota colgando de él. Se
/// estira al reproducir y se encoge al pausar.
class GotaHangingEdge extends StatelessWidget {
  final bool playing;
  static const double height = 150;
  static const double edge = 10;

  /// Falso donde Gota ya está en otro sitio: sólo cuelgan unas gotas.
  final bool face;

  const GotaHangingEdge({super.key, required this.playing, this.face = true});

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    if (!face) {
      return ExcludeSemantics(child: CustomPaint(size: const Size(double.infinity, 104), painter: _DropsPainter(tones)));
    }
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: GotaLoop(
          running: playing && tones.character,
          period: const Duration(milliseconds: 2600),
          builder: (context, sway) => TweenAnimationBuilder<double>(
            tween: Tween(end: playing ? 122 : 88),
            duration:
                MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 420),
            curve: const Cubic(.77, 0, .175, 1),
            builder: (_, length, __) => CustomPaint(
              size: const Size(double.infinity, height),
              painter: _HangingPainter(tones, sway, playing, length),
            ),
          ),
        ),
      ),
    );
  }
}

class _DropsPainter extends CustomPainter {
  const _DropsPainter(this.tones);
  final GotaTones tones;

  @override
  void paint(Canvas canvas, Size size) {
    const edge = GotaHangingEdge.edge;
    final ink = Paint()..color = tones.zoneIsDark && !tones.isNight ? tones.zone : tones.ink;
    canvas.drawRect(Rect.fromLTWH(0, -1, size.width, edge + 1.5), ink);
    for (final (x, radius, length) in const [(196.0, 9.0, 30.0), (150.0, 15.0, 74.0), (98.0, 11.0, 46.0), (54.0, 7.0, 22.0)]) {
      canvas.drawPath(drip(size.width - x, edge, radius, length, 14), ink);
    }
  }

  @override
  bool shouldRepaint(_DropsPainter old) => old.tones != tones;
}

class _HangingPainter extends CustomPainter {
  _HangingPainter(this.tones, this.sway, this.playing, this.length) : super(repaint: sway);
  final GotaTones tones;
  final Animation<double> sway;
  final bool playing;
  final double length;

  @override
  void paint(Canvas canvas, Size size) {
    const edge = GotaHangingEdge.edge;
    final ink = Paint()..color = tones.zoneIsDark && !tones.isNight ? tones.zone : tones.ink;
    canvas.drawRect(Rect.fromLTWH(0, -1, size.width, edge + 1.5), ink);
    if (!tones.character) return;
    final x = size.width - 78, cy = edge + length - 40;
    canvas.save();
    canvas.translate(x, edge);
    canvas.skew(math.tan((sway.value - .5) * 4.8 * math.pi / 180), 0);
    canvas.translate(-x, -edge);
    canvas.drawPath(drip(x, edge, 40, length, 26), ink);
    if (playing) paintGotaHeadphones(canvas, x - 37, x + 37, cy - 8, 46, tones.accent);
    canvas.translate(x, cy);
    paintGotaFace(canvas, playing ? GotaFace.happy : GotaFace.asleep, tones.eye, tones.ink, scale: 1.05);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HangingPainter old) =>
      old.tones != tones || old.playing != playing || old.length != length || old.sway != sway;
}

/// Bienvenida: Gota cae sobre un charco cuyas ondas son los surcos de un disco.
class GotaDisc extends StatelessWidget {
  const GotaDisc({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: AspectRatio(
          aspectRatio: 340 / 290,
          child: CustomPaint(painter: _DiscPainter(GotaTones.of(context))),
        ),
      );
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter(this.tones);
  final GotaTones tones;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 340);
    canvas.translate(0, -40);
    final ink = Paint()..color = tones.ink;
    canvas.drawPath(
      gotaPath('M14 262C8 232 58 214 92 205C140 193 214 192 256 207C296 214 336 236 326 264C320 284 300 288 290 300'
          'C284 314 270 312 262 304C240 316 206 324 170 323C128 324 92 316 70 306C56 318 40 312 42 298C26 290 16 280 14 262Z'),
      ink,
    );
    Rect groove(double rx) => Rect.fromCenter(center: const Offset(170, 262), width: rx * 2, height: rx * .72);
    final line = Paint()
      ..color = tones.eye.withValues(alpha: .5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    for (final rx in const [138.0, 118.0, 98.0, 78.0]) {
      canvas.drawOval(groove(rx), line);
    }
    canvas.drawOval(groove(56), Paint()..color = tones.accent);
    if (tones.character) {
      canvas.save();
      canvas.translate(92, 76);
      canvas.scale(1.3);
      for (final x in const [42.0, 78.0]) {
        canvas.drawOval(Rect.fromCenter(center: Offset(x, 130), width: 26, height: 15), ink);
      }
      canvas.drawPath(
        gotaPath('M16 90C-2 84 -14 68 -16 50'),
        Paint()
          ..color = tones.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(gotaPath(_standing), ink);
      paintGotaHeadphones(canvas, 10, 110, 76, 70, tones.soft);
      canvas.translate(60, 84);
      paintGotaFace(canvas, GotaFace.looking, tones.eye, tones.ink, look: const Offset(-2, 1));
      canvas.restore();
    }
    canvas.drawPath(
      gotaPath('M304 128C304 144 282 144 282 128C282 118 290 110 293 100C296 110 304 118 304 128Z'
          'M52 176C52 186 38 186 38 176C38 169 43 164 45 157C47 164 52 169 52 176Z'),
      ink,
    );
  }

  @override
  bool shouldRepaint(_DiscPainter old) => old.tones != tones;
}
