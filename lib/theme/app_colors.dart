import 'package:flutter/material.dart';

import '../skins/skin_palette.dart';

/// Papeles de color de las pantallas compartidas. Con el tema original dan los
/// valores de siempre (blancos con transparencia sobre fondos oscuros); con
/// otro tema salen de su [SkinPalette].
///
/// Reglas: texto e iconos sobre el fondo o una tarjeta, [onSurface] / [ink];
/// sobre un relleno `AppTheme.primary`, [onPrimary]; sobre una carátula o un
/// degradado de carátula, `Colors.white` tal cual.
abstract final class AppColors {
  static SkinPalette? _skin;

  /// Lo fija `SkinProvider`; null es el tema original.
  static SkinPalette? get skin => _skin;
  static set skin(SkinPalette? value) => _skin = value;

  static bool get isDark => _skin?.isDark ?? true;

  static Color get onSurface => _skin?.onSurface ?? Colors.white;
  static Color get onPrimary => _skin?.onPrimary ?? Colors.white;

  static Color get onPrimary70 => _skin?.onPrimary.withValues(alpha: 0.8) ?? Colors.white70;

  /// [onSurface] con la opacidad [alpha]. Por debajo de 0,3 es un relleno o una
  /// línea y se respeta; a partir de ahí es texto o un icono, y en un tema se
  /// reparte entre su opacidad mínima legible y 1 sin perder la jerarquía.
  static Color ink(double alpha) {
    final skin = _skin;
    if (skin == null) return Colors.white.withValues(alpha: alpha);
    if (alpha < 0.3) return skin.onSurface.withValues(alpha: alpha);
    final floor = skin.mutedFloor;
    return skin.onSurface.withValues(alpha: (floor + (1 - floor) * (alpha - 0.3) / 0.7).clamp(0.0, 1.0));
  }

  static Color get ink70 => _skin == null ? Colors.white70 : ink(0.7);
  static Color get ink60 => _skin == null ? Colors.white60 : ink(0.6);
  static Color get ink54 => _skin == null ? Colors.white54 : ink(0.54);
  static Color get ink38 => _skin == null ? Colors.white38 : ink(0.38);
  static Color get ink30 => _skin == null ? Colors.white30 : ink(0.3);
  static Color get ink24 => _skin == null ? Colors.white24 : ink(0.24);
  static Color get divider => _skin == null ? Colors.white12 : ink(0.14);
  static Color get ink10 => _skin == null ? Colors.white10 : ink(0.1);

  /// Hojas inferiores (opciones del reproductor, cola, letra).
  static Color get sheet => _skin?.sheet ?? const Color(0xFF1A1A1A);

  /// Parte alta del fondo del reproductor y de la letra, teñida con el color de
  /// la carátula.
  static Color artTint(Color art) {
    final skin = _skin;
    if (skin == null) return art.withValues(alpha: 0.4);
    return Color.lerp(skin.backgroundTop, art, skin.isDark ? 0.35 : 0.18)!;
  }

  static Color get artBase => _skin?.backgroundBottom ?? const Color(0xFF0D0D0D);
  static Color get lyricsScrim => _skin?.sheet.withValues(alpha: 0.96) ?? Colors.black.withValues(alpha: 0.82);
  static Color get queueScrim => _skin?.sheet.withValues(alpha: 0.96) ?? Colors.black.withValues(alpha: 0.75);

  /// Los grises que el detalle de playlist y el reproductor usan para texto
  /// secundario.
  static Color grey(int shade) => _skin == null ? Colors.grey[shade]! : ink((1000 - shade) / 1000);

  static Color get spotify => _skin?.success ?? Colors.green.shade400;

  /// Fondo de lo que en el original es negro liso o casi.
  static Color get base => _skin?.backgroundTop ?? Colors.black;
  static Color get shadow => _skin?.shadow ?? Colors.black;

  static Color get danger => _skin?.danger ?? Colors.redAccent;
  static Color get dangerStrong => _skin?.danger ?? Colors.redAccent.shade700;
  static Color get dangerFill => _skin?.danger ?? Colors.red;
  static Color get dangerText => _skin?.danger ?? Colors.red.shade100;
  static Color get dangerSoft => _skin?.danger ?? Colors.redAccent.shade100;
  static Color get warning => _skin?.warning ?? Colors.orangeAccent;
  static Color get warningSoft => _skin?.warning ?? Colors.orangeAccent.shade100;
  static Color get caution => _skin?.caution ?? Colors.amberAccent;
  static Color get success => _skin?.success ?? Colors.greenAccent;

  /// Lo que habla de transiciones entre canciones.
  static Color get transition => _skin?.primaryLight ?? Colors.tealAccent;
}
