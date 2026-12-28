import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'canto_options.dart';

/// Una letra con ancho variable: qué ejes tiene y cuánto pesa en los lomos.
class _Face {
  final String family;
  final double minWidth, maxWidth, weight, height;
  const _Face(this.family, this.minWidth, this.maxWidth, this.weight, this.height);
  bool get stretches => maxWidth > minWidth;
}

const _faces = {
  CantoLetter.grotesca: _Face('Canto Archivo', 62, 125, 850, 1),
  CantoLetter.ancha: _Face('Canto Anybody', 78, 150, 800, .9),
  CantoLetter.clarendon: _Face('Canto Besley', 100, 100, 800, .88),
  CantoLetter.mono: _Face('Canto Martian', 75, 112.5, 650, .82),
};

/// Cuerpo, ancho y líneas con los que un título entra en su lomo.
class SpineFit {
  final double size, width;
  final int lines;
  const SpineFit(this.size, this.width, this.lines);
}

/// Mide cada título una sola vez por letra (a cuerpo 100, estrecho y normal) y
/// de ahí saca el ajuste para cualquier hueco sin volver a medir.
abstract final class CantoLettering {
  static const _limit = 3000;
  static final LinkedHashMap<String, (double, double, double)> _widths = LinkedHashMap();

  static int get cached => _widths.length;

  static double _weight(_Face f, bool calm) => calm ? f.weight - 190 : f.weight;

  static double _measure(String text, _Face f, double width, double weight) {
    final p = TextPainter(
      text: TextSpan(text: text, style: _raw(f, 100, width, weight)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final w = p.width;
    p.dispose();
    return w;
  }

  static TextStyle _raw(_Face f, double size, double width, double weight) => TextStyle(
        fontFamily: f.family,
        fontSize: size,
        height: 1.02,
        letterSpacing: 0,
        fontWeight: FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)],
        fontVariations: [FontVariation('wght', weight), if (f.stretches) FontVariation('wdth', width)],
      );

  static (double, double, double) _widthsOf(String text, CantoLook look) {
    final f = _faces[look.letter]!;
    final key = '${look.letter.index}${look.calm ? 'c' : 'd'}$text';
    final hit = _widths.remove(key);
    if (hit != null) return _widths[key] = hit;
    final weight = _weight(f, look.calm);
    final normal = _measure(text, f, 100, weight);
    final value = f.stretches
        ? (_measure(text, f, f.minWidth, weight), normal, look.calm ? normal : _measure(text, f, f.maxWidth, weight))
        : (normal, normal, normal);
    if (_widths.length >= _limit) _widths.remove(_widths.keys.first);
    return _widths[key] = value;
  }

  /// El mayor cuerpo (hasta [max]) con el que [text] cabe en [length] de largo y
  /// [thickness] de ancho, estrechando la letra antes de encogerla. Si queda
  /// pequeño y el lomo es ancho, se parte en dos líneas.
  static SpineFit fit(String text, CantoLook look, {required double length, required double thickness, required double max}) {
    final f = _faces[look.letter]!;
    final (narrow, normal, wide) = _widthsOf(text, look);
    if (narrow <= 0) return SpineFit(max, 100, 1);
    final top = math.max(8.0, math.min(max, thickness - 8) * f.height);
    final single = math.min(top, length / narrow * 100);
    if (single < math.min(14, top) && thickness >= 38 && text.contains(' ')) {
      final two = math.min(math.min(top, (thickness - 10) / 2.1), length / (narrow * .62) * 100);
      if (two > single) return SpineFit(math.max(9, two.floorToDouble()), f.minWidth, 2);
    }
    final size = math.max(9.0, (single * 2).floorToDouble() / 2);
    if (!f.stretches) return SpineFit(size, 100, 1);
    final room = length / size * 100;
    final double width;
    if (room >= wide) {
      width = look.calm ? 100 : f.maxWidth;
    } else if (room >= normal) {
      width = look.calm ? 100 : 100 + (f.maxWidth - 100) * (room - normal) / math.max(1, wide - normal);
    } else {
      width = f.minWidth + (100 - f.minWidth) * ((room - narrow) / math.max(1, normal - narrow)).clamp(0.0, 1.0);
    }
    // Pocos anchos distintos: cada uno es una instancia más de la fuente.
    return SpineFit(size, math.max(f.minWidth, (width / 4).floorToDouble() * 4), 1);
  }

  static TextStyle style(CantoLook look, SpineFit fit, Color color) {
    final f = _faces[look.letter]!;
    return _raw(f, fit.size, fit.width, _weight(f, look.calm)).copyWith(color: color);
  }

  /// Títulos de pantalla y de estante, sin estirar en lo tranquilo.
  static TextStyle heading(CantoLook look, double size, {Color? color}) {
    final f = _faces[look.letter]!;
    return _raw(f, size * (look.calm ? 1 : f.height), look.calm || !f.stretches ? 100 : math.min(112, f.maxWidth),
            _weight(f, look.calm))
        .copyWith(color: color ?? look.ink, height: 1.12, letterSpacing: -.2);
  }
}
