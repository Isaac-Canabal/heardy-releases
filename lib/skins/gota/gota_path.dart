import 'dart:ui';

final _cache = <String, Path>{};

/// Un trazado SVG ya convertido. Sólo para los dibujos fijos del tema: quedan
/// en memoria.
Path gotaPath(String d) => _cache[d] ??= parseSvgPath(d);

/// Subconjunto de SVG que usan los dibujos: M L H V C Q A Z, absolutos y
/// relativos, con repeticiones implícitas y números pegados («0-2.5»).
Path parseSvgPath(String d) {
  final tokens = RegExp(r'[MmLlHhVvCcQqAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)').allMatches(d).map((m) => m[0]!).toList();
  final path = Path();
  var i = 0;
  var command = '';
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  double next() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    if (RegExp('[A-Za-z]').hasMatch(tokens[i])) command = tokens[i++];
    final relative = command == command.toLowerCase();
    final ox = relative ? x : 0.0, oy = relative ? y : 0.0;
    switch (command.toUpperCase()) {
      case 'M':
        x = ox + next();
        y = oy + next();
        path.moveTo(x, y);
        startX = x;
        startY = y;
        command = relative ? 'l' : 'L';
      case 'L':
        x = ox + next();
        y = oy + next();
        path.lineTo(x, y);
      case 'H':
        x = ox + next();
        path.lineTo(x, y);
      case 'V':
        y = oy + next();
        path.lineTo(x, y);
      case 'C':
        final x1 = ox + next(), y1 = oy + next(), x2 = ox + next(), y2 = oy + next();
        x = ox + next();
        y = oy + next();
        path.cubicTo(x1, y1, x2, y2, x, y);
      case 'Q':
        final x1 = ox + next(), y1 = oy + next();
        x = ox + next();
        y = oy + next();
        path.quadraticBezierTo(x1, y1, x, y);
      case 'A':
        final rx = next(), ry = next(), rotation = next();
        final large = next() == 1, clockwise = next() == 1;
        x = ox + next();
        y = oy + next();
        path.arcToPoint(Offset(x, y),
            radius: Radius.elliptical(rx, ry), rotation: rotation, largeArc: large, clockwise: clockwise);
      case 'Z':
        path.close();
        x = startX;
        y = startY;
      default:
        throw FormatException('Trazado no válido', d, i);
    }
  }
  return path;
}

/// Una gota que cuelga de `y = base` en [x]; la punta queda en `base + length`.
Path drip(double x, double base, double radius, double length, [double fillet = 12]) {
  final path = Path();
  if (length <= 0) return path;
  if (length < radius * 2 + fillet) {
    final k = radius + fillet * .5;
    return path
      ..moveTo(x - k, base - 1)
      ..lineTo(x - k, base)
      ..cubicTo(x - radius * .7, base, x - radius * .95, base + length, x, base + length)
      ..cubicTo(x + radius * .95, base + length, x + radius * .7, base, x + k, base)
      ..lineTo(x + k, base - 1)
      ..close();
  }
  final n = radius * .62, b = base + length - radius;
  final m = b - radius * 3.4 > base + fillet ? b - radius * 3.4 : base + fillet;
  return path
    ..moveTo(x - n - fillet, base - 1)
    ..lineTo(x - n - fillet, base)
    ..cubicTo(x - n - fillet * .3, base, x - n, base + fillet * .3, x - n, base + fillet)
    ..lineTo(x - n, m)
    ..cubicTo(x - n, m + (b - m) * .5, x - radius, b - (b - m) * .45, x - radius, b)
    ..arcToPoint(Offset(x + radius, b), radius: Radius.circular(radius), clockwise: false)
    ..cubicTo(x + radius, b - (b - m) * .45, x + n, m + (b - m) * .5, x + n, m)
    ..lineTo(x + n, base + fillet)
    ..cubicTo(x + n, base + fillet * .3, x + n + fillet * .3, base, x + n + fillet, base)
    ..lineTo(x + n + fillet, base - 1)
    ..close();
}
