import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Un trazo de un icono: ruta SVG sobre una caja de 24.
class _Trace {
  final String d;
  final bool filled;
  final double width;
  const _Trace(this.d, {this.filled = false, this.width = 1.5});
}

/// Iconos de Noir, los mismos trazos de la maqueta más los que Heardy necesita.
enum NoirGlyph {
  home([
    _Trace(
        'M4 11 12 4l8 7v8.5a.5.5 0 0 1-.5.5H15v-5.5a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1V20H4.5a.5.5 0 0 1-.5-.5z')
  ]),
  explore([_Trace('M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0-17 0zM15.3 8.7l-1.9 4.7-4.7 1.9 1.9-4.7z')]),
  library([
    _Trace('M5.2 9h1.6A1.2 1.2 0 0 1 8 10.2v8.6A1.2 1.2 0 0 1 6.8 20H5.2A1.2 1.2 0 0 1 4 18.8v-8.6A1.2 1.2 0 0 1 5.2 9z'
        'M11.2 4h1.6A1.2 1.2 0 0 1 14 5.2v13.6a1.2 1.2 0 0 1-1.2 1.2h-1.6a1.2 1.2 0 0 1-1.2-1.2V5.2A1.2 1.2 0 0 1 11.2 4z'
        'M17.2 7h1.6A1.2 1.2 0 0 1 20 8.2v10.6a1.2 1.2 0 0 1-1.2 1.2h-1.6a1.2 1.2 0 0 1-1.2-1.2V8.2A1.2 1.2 0 0 1 17.2 7z')
  ]),
  statistics([_Trace('M4 4v14.5a1.5 1.5 0 0 0 1.5 1.5H20M7.5 14.5l3.7-4.2 3 2.5L19.5 7')]),
  search([_Trace('M4.5 10.8a6.3 6.3 0 1 0 12.6 0a6.3 6.3 0 1 0-12.6 0zM15.5 15.5l4.5 4.5')]),
  bell([_Trace('M6.5 16.5V11a5.5 5.5 0 0 1 11 0v5.5l1.5 1H5zM10.2 20a2 2 0 0 0 3.6 0')]),
  tune([_Trace('M4 7h9M17 7h3M4 12h3M11 12h9M4 17h9M17 17h3M15 5.2v3.6M9 10.2v3.6M15 15.2v3.6')]),
  plus([_Trace('M12 5v14M5 12h14')]),
  next([_Trace('M9.5 6l6 6-6 6')]),
  previous([_Trace('M14.5 6l-6 6 6 6')]),
  down([_Trace('M5 9l7 7 7-7')]),
  dots([
    _Trace(
        'M3.5 12a1.5 1.5 0 1 0 3 0a1.5 1.5 0 1 0-3 0zM10.5 12a1.5 1.5 0 1 0 3 0a1.5 1.5 0 1 0-3 0zM17.5 12a1.5 1.5 0 1 0 3 0a1.5 1.5 0 1 0-3 0z',
        filled: true)
  ]),
  dotsVertical([
    _Trace(
        'M10.5 5.5a1.5 1.5 0 1 0 3 0a1.5 1.5 0 1 0-3 0zM10.5 12a1.5 1.5 0 1 0 3 0a1.5 1.5 0 1 0-3 0zM10.5 18.5a1.5 1.5 0 1 0 3 0a1.5 1.5 0 1 0-3 0z',
        filled: true)
  ]),
  play([_Trace('M8 5.3v13.4a.6.6 0 0 0 .9.5l11-6.7a.6.6 0 0 0 0-1l-11-6.7a.6.6 0 0 0-.9.5z', filled: true)]),
  pause([
    _Trace(
        'M7.3 4.8h2a1 1 0 0 1 1 1v12.4a1 1 0 0 1-1 1h-2a1 1 0 0 1-1-1V5.8a1 1 0 0 1 1-1z'
        'M14.7 4.8h2a1 1 0 0 1 1 1v12.4a1 1 0 0 1-1 1h-2a1 1 0 0 1-1-1V5.8a1 1 0 0 1 1-1z',
        filled: true)
  ]),
  skipNext([
    _Trace('M4.5 5.6v12.8a.6.6 0 0 0 .95.5L15 12.5a.6.6 0 0 0 0-1L5.45 5.1a.6.6 0 0 0-.95.5z', filled: true),
    _Trace('M18.5 5v14', width: 2)
  ]),
  skipPrevious([
    _Trace('M19.5 5.6v12.8a.6.6 0 0 1-.95.5L9 12.5a.6.6 0 0 1 0-1l9.55-6.4a.6.6 0 0 1 .95.5z', filled: true),
    _Trace('M5.5 5v14', width: 2)
  ]),
  shuffle([
    _Trace(
        'M3.5 7h3.2a4 4 0 0 1 3.3 1.8l3.8 6a4 4 0 0 0 3.3 1.9h3.4M3.5 16.7h3.2a4 4 0 0 0 3.3-1.8M14 8.6A4 4 0 0 1 17.1 7h3.4M18 4.5 20.5 7 18 9.5M18 14.2l2.5 2.5-2.5 2.5')
  ]),
  repeat([
    _Trace('M4 11.5V10a3 3 0 0 1 3-3h12.5M20 12.5V14a3 3 0 0 1-3 3H4.5M17 4.5 19.5 7 17 9.5M7 14.5 4.5 17 7 19.5')
  ]),
  repeatOne([
    _Trace(
        'M4 11.5V10a3 3 0 0 1 3-3h12.5M20 12.5V14a3 3 0 0 1-3 3H4.5M17 4.5 19.5 7 17 9.5M7 14.5 4.5 17 7 19.5M11.2 10.9l1.3-.9v4.2')
  ]),
  lyrics([
    _Trace(
        'M5.5 4.5h13A1.5 1.5 0 0 1 20 6v9a1.5 1.5 0 0 1-1.5 1.5H11L7.5 20v-3.5h-2A1.5 1.5 0 0 1 4 15V6a1.5 1.5 0 0 1 1.5-1.5zM8 9h8M8 12.3h5')
  ]),
  queue([_Trace('M4 6.5h16M10 12h10M4 17.5h16'), _Trace('M4 9.8v4.4L7.3 12z', filled: true)]),
  mix([_Trace('M3.5 12a5.5 5.5 0 1 0 11 0a5.5 5.5 0 1 0-11 0zM9.5 12a5.5 5.5 0 1 0 11 0a5.5 5.5 0 1 0-11 0z')]),
  addToList([_Trace('M4 6.5h16M4 12h9M4 17.5h9M17.5 11.5v8M13.5 15.5h8')]),
  download([_Trace('M12 4.5v10.5M7.5 11l4.5 4.5 4.5-4.5M5 19.5h14')]),
  check([_Trace('M5 12.5l4.5 4.5L19 7.5')]),
  folder([
    _Trace('M4 18V6.5A1.5 1.5 0 0 1 5.5 5H9l2 2.5h7.5A1.5 1.5 0 0 1 20 9v9a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 18z')
  ]),
  link([
    _Trace(
        'M10 14l4-4M11 7.5l1.8-1.8a4 4 0 0 1 5.6 5.6L16.5 13M13 16.5l-1.8 1.8a4 4 0 0 1-5.6-5.6L7.5 11')
  ]),
  clock([_Trace('M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0-17 0zM12 7.5V12l3 2')]),
  close([_Trace('M6 6l12 12M18 6 6 18')]),
  inbox([_Trace('M4 13.5 6.5 5h11L20 13.5v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1zM4 13.5h4.5l1 2.5h5l1-2.5H20')]),
  friends([
    _Trace(
        'M5.8 8.5a3.2 3.2 0 1 0 6.4 0a3.2 3.2 0 1 0-6.4 0zM3 19c.4-3.4 2.8-5.2 6-5.2s5.6 1.8 6 5.2M15 5.6a3.2 3.2 0 0 1 0 5.8M17.4 14.3c2 .7 3.3 2.3 3.6 4.7')
  ]),
  person([_Trace('M8.2 8.2a3.8 3.8 0 1 0 7.6 0a3.8 3.8 0 1 0-7.6 0zM4.5 20c.5-4 3.5-6.2 7.5-6.2c4 0 7 2.2 7.5 6.2')]),
  spark([_Trace('M12 4c.8 4.8 3.2 7.2 8 8-4.8.8-7.2 3.2-8 8-.8-4.8-3.2-7.2-8-8 4.8-.8 7.2-3.2 8-8z')]),
  settings([
    _Trace('M8.8 12a3.2 3.2 0 1 0 6.4 0a3.2 3.2 0 1 0-6.4 0z'
        'M12 3.5v2.3M12 18.2v2.3M3.5 12h2.3M18.2 12h2.3M6 6l1.6 1.6M16.4 16.4 18 18M18 6l-1.6 1.6M7.6 16.4 6 18')
  ]),
  refresh([_Trace('M19.5 12a7.5 7.5 0 1 1-2.2-5.3L19.5 9M19.5 4.5V9H15')]),
  sort([_Trace('M7.5 5v14M4 15.5 7.5 19l3.5-3.5M16.5 19V5M13 8.5 16.5 5 20 8.5')]),
  edit([_Trace('M4.5 19.5l1-4L16 5a1.8 1.8 0 0 1 3 3L8.5 18.5zM14.5 6.5l3 3')]),
  trash([_Trace('M5 7h14M9.5 7V4.5h5V7M7 7l.8 12.5h8.4L17 7M10.5 10.5v5.5M13.5 10.5v5.5')]),
  drag([_Trace('M5 9h14M5 15h14')]),
  music([_Trace('M6 17.5a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0zM11 17.5V5.5l7.5-1.5v11M13.5 15a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0z')]);

  const NoirGlyph(this._traces);
  final List<_Trace> _traces;

  static final Map<NoirGlyph, List<Path>> _cache = {};
  /// Lo que ocupa el dibujo dentro de su caja de 24.
  Rect get bounds => _paths.map((p) => p.getBounds()).reduce((a, b) => a.expandToInclude(b));

  List<Path> get _paths => _cache[this] ??= [for (final t in _traces) parseNoirPath(t.d)];
}

final _token = RegExp(r'[a-zA-Z]|-?(?:\d*\.\d+|\d+)');

/// Lector del subconjunto de rutas SVG que usan los iconos: M L H V C S (tras
/// una curva) A Z y sus relativos, con repeticiones implícitas.
Path parseNoirPath(String d) {
  final tokens = [for (final m in _token.allMatches(d)) m[0]!];
  final path = Path();
  var i = 0;
  var command = '';
  var at = Offset.zero, start = Offset.zero, control = Offset.zero;
  double n() => double.parse(tokens[i++]);
  Offset p(bool rel) {
    final v = Offset(n(), n());
    return rel ? at + v : v;
  }

  while (i < tokens.length) {
    if (tokens[i].contains(RegExp('[a-zA-Z]'))) command = tokens[i++];
    final rel = command == command.toLowerCase();
    switch (command.toUpperCase()) {
      case 'M':
        start = at = p(rel);
        path.moveTo(at.dx, at.dy);
        command = rel ? 'l' : 'L';
      case 'L':
        at = p(rel);
        path.lineTo(at.dx, at.dy);
      case 'H':
        final x = n();
        at = Offset(rel ? at.dx + x : x, at.dy);
        path.lineTo(at.dx, at.dy);
      case 'V':
        final y = n();
        at = Offset(at.dx, rel ? at.dy + y : y);
        path.lineTo(at.dx, at.dy);
      case 'C':
        final a = p(rel), b = p(rel), c = p(rel);
        path.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
        control = b;
        at = c;
      case 'S':
        final a = at * 2 - control, b = p(rel), c = p(rel);
        path.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
        control = b;
        at = c;
      case 'A':
        final radius = Radius.elliptical(n(), n());
        final rotation = n();
        final large = n() != 0, sweep = n() != 0;
        at = p(rel);
        path.arcToPoint(at, radius: radius, rotation: rotation, largeArc: large, clockwise: sweep);
      case 'Z':
        path.close();
        at = start;
        if (i < tokens.length && !tokens[i].contains(RegExp('[a-zA-Z]'))) {
          throw FormatException('Ruta mal formada', d);
        }
      default:
        throw FormatException('Orden no admitida', command);
    }
  }
  return path;
}

class NoirIcon extends StatelessWidget {
  final NoirGlyph glyph;
  final double size;
  final Color? color;

  /// Halo del icono activo de la navegación.
  final Color? glow;

  const NoirIcon(this.glyph, {super.key, this.size = 24, this.color, this.glow});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _GlyphPainter(glyph, color ?? IconTheme.of(context).color ?? Colors.white, glow),
      );
}

class _GlyphPainter extends CustomPainter {
  final NoirGlyph glyph;
  final Color color;
  final Color? glow;
  const _GlyphPainter(this.glyph, this.color, this.glow);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(math.min(size.width, size.height) / 24);
    final paths = glyph._paths;
    void draw(Color c, MaskFilter? blur) {
      for (var i = 0; i < paths.length; i++) {
        final t = glyph._traces[i];
        canvas.drawPath(
          paths[i],
          Paint()
            ..color = c
            ..maskFilter = blur
            ..style = t.filled ? PaintingStyle.fill : PaintingStyle.stroke
            ..strokeWidth = t.width
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
    }

    if (glow != null && glow!.a > 0) draw(glow!, const MaskFilter.blur(BlurStyle.normal, 5));
    draw(color, null);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color || old.glow != glow;
}
