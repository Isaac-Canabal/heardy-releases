import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/skin_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../skin_options.dart';
import '../skin_palette.dart';
import 'noir_strings.dart';
import '../skin_strings.dart';

const kNoirSans = 'Noir Figtree';
const kNoirSerif = 'Noir Frank Ruhl';
const kNoirMark = 'Noir Marca';

/// Margen lateral de las pantallas de Noir.
const double kNoirGutter = 20;

/// Curvas de la maqueta: salir y deslizar.
const Curve kNoirOut = Cubic(.23, 1, .32, 1);

/// Un color de acento. [light] es para texto y líneas sobre negro, [fill] para
/// rellenos y [onFill] lo que va encima; [glow] es el de los resplandores.
enum NoirAccent {
  carmesi(Color(0xFFFF4459), Color(0xFFFF3B50), Color(0xFFE02A40), Color(0xFFFFFFFF), [1, .2, .28]),
  ambar(Color(0xFFFFB04A), Color(0xFFFFA537), Color(0xFFF2A03A), Color(0xFF1C0F02), [1, .6, .16]),
  azul(Color(0xFF7EA6FF), Color(0xFF5087FF), Color(0xFF3464DE), Color(0xFFFFFFFF), [.26, .46, 1]),
  verde(Color(0xFF4FDC9B), Color(0xFF32D78C), Color(0xFF35C987), Color(0xFF02150C), [.12, .78, .5]);

  const NoirAccent(this.light, this.glow, this.fill, this.onFill, this.tone);
  final Color light;
  final Color glow;
  final Color fill;
  final Color onFill;

  /// Proporción de rojo, verde y azul de su luz en las ilustraciones.
  final List<double> tone;

  SkinText get label => switch (this) {
        carmesi => NoirStrings.crimson,
        ambar => NoirStrings.amber,
        azul => NoirStrings.blue,
        verde => NoirStrings.green,
      };
}

enum NoirPlayerStyle { vinilo, portada }

/// Las ilustraciones son negras con una sola luz carmesí. La parte del rojo que
/// pasa de los otros canales es esa luz: se retira y se devuelve con el tono del
/// acento, sin tocar los grises. null = ya están en carmesí.
List<double>? noirArtMatrix(NoirAccent accent) {
  if (accent == NoirAccent.carmesi) return null;
  const s = [1.0, .2, .28];
  final d = accent.tone;
  final k = 1 / (s[0] - s[1]);
  return [
    for (var i = 0; i < 3; i++) ...() {
      final a = (d[i] - (i == 2 ? s[2] : s[1])) * k;
      final row = [a, -a, 0.0, 0.0, 0.0];
      row[i == 2 ? 2 : 1] += 1;
      return row;
    }(),
    0, 0, 0, 1, 0,
  ];
}

/// Una portada de cualquier color pasada a la luz del acento.
List<double> noirCoverMatrix(NoirAccent accent) {
  const luma = [.2126, .7152, .0722];
  return [
    for (final tone in accent.tone) ...[
      for (final l in luma) l * (.22 + .78 * tone) * 1.35,
      0,
      0,
    ],
    0, 0, 0, 1, 0,
  ];
}

/// Las opciones de Noir ya leídas.
@immutable
class NoirLook {
  final SkinOptions options;
  const NoirLook(this.options);

  /// Reconstruye a quien la pide cuando cambian.
  static NoirLook of(BuildContext context) => NoirLook(context.watch<SkinProvider>().options);

  static const kAccent = 'accent';
  static const kPlayer = 'player';
  static const kGlow = 'glow';
  static const kTint = 'tintCovers';
  static const kFeatured = 'homeFeatured';
  static const kForYou = 'homeForYou';
  static const kRecent = 'homeRecent';

  NoirAccent get accent => options.choice(kAccent, NoirAccent.values, or: NoirAccent.carmesi);
  NoirPlayerStyle get player => options.choice(kPlayer, NoirPlayerStyle.values, or: NoirPlayerStyle.vinilo);
  bool get glow => options.flag(kGlow, or: true);
  bool get tintCovers => options.flag(kTint);
  bool get showFeatured => options.flag(kFeatured, or: true);
  bool get showForYou => options.flag(kForYou, or: true);
  bool get showRecent => options.flag(kRecent, or: true);

  Color glowColor(double alpha) => accent.glow.withValues(alpha: glow ? alpha : 0);
}

SkinPalette noirPalette(SkinOptions options) {
  final accent = NoirLook(options).accent;
  return SkinPalette(
    brightness: Brightness.dark,
    backgroundTop: const Color(0xFF040203),
    surface: const Color(0xFF110C0D),
    surfaceLight: const Color(0xFF191213),
    sheet: const Color(0xFF0E090A),
    onSurface: const Color(0xFFF8F1F0),
    primary: accent.fill,
    onPrimary: accent.onFill,
    primaryLight: accent.light,
    primaryGradient: [accent.fill, accent.fill],
    navigation: const Color(0xFF070405),
    danger: const Color(0xFFFF6B6B),
    warning: const Color(0xFFFFB04A),
    caution: const Color(0xFFE8CF6A),
    success: const Color(0xFF4FDC9B),
    mutedFloor: .6,
  );
}

/// Colores fijos de Noir que no están en la paleta compartida.
abstract final class NoirColors {
  static const ground = Color(0xFF040203);
  static const card = Color(0xFF0D090A);
  static const line = Color(0x1CFFFFFF);

  /// Texto secundario y terciario (7,9:1 y 5,6:1 sobre el fondo).
  static const soft = Color(0xFFB0A4A4);
  static const faint = Color(0xFF8F8384);
}

/// Títulos con la serif de la maqueta.
TextStyle noirSerif(double size, {Color? color, double height = 1.04}) => TextStyle(
      fontFamily: AppTheme.displayFont ?? kNoirSerif,
      fontWeight: FontWeight.w400,
      fontSize: size,
      height: height,
      letterSpacing: -.018 * size,
      wordSpacing: .07 * size,
      color: color ?? AppColors.onSurface,
    );

TextStyle noirSans(double size, {Color? color, FontWeight weight = FontWeight.w400, double? height}) =>
    TextStyle(fontSize: size, fontWeight: weight, height: height, color: color ?? AppColors.onSurface);

const kNoirFigures = [FontFeature.tabularFigures()];

bool noirReducedMotion(BuildContext context) => MediaQuery.disableAnimationsOf(context);
