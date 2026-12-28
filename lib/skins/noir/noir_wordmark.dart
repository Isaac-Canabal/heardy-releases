import 'package:flutter/material.dart';

import 'noir_style.dart';

/// HEARDY con media luna en lugar de la D.
class NoirWordmark extends StatelessWidget {
  final double size;
  const NoirWordmark({super.key, this.size = 29});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: kNoirMark,
      fontSize: size,
      height: 1.05,
      letterSpacing: size * .2,
      color: const Color(0xFFF8F1F0),
      fontWeight: FontWeight.w400,
    );
    return Semantics(
      label: 'Heardy',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('HEAR', textScaler: TextScaler.noScaling, style: style),
        CustomPaint(
            size: Size(size * .62, size * .8), painter: _MoonPainter(NoirLook.of(context).accent)),
        SizedBox(width: size * .16),
        Text('Y', textScaler: TextScaler.noScaling, style: style),
      ]),
    );
  }
}

class _MoonPainter extends CustomPainter {
  final NoirAccent accent;
  const _MoonPainter(this.accent);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height / 2;
    final rect = Rect.fromCircle(center: Offset(0, r), radius: r);
    canvas.drawArc(
      rect,
      -1.5707963,
      3.1415927,
      true,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(.75, -.1),
          radius: .75,
          colors: [accent.light, accent.fill, Color.lerp(accent.fill, Colors.black, .72)!],
          stops: const [0, .45, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_MoonPainter old) => old.accent != accent;
}
