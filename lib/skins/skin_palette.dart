import 'package:flutter/material.dart';

/// Colores de un tema. Todo lo que comparten las pantallas de Heardy sale de
/// aquí (vía `AppTheme` y `AppColors`), así que una pantalla que el tema no
/// redibuje también se ve bien con él, sea claro u oscuro.
@immutable
class SkinPalette {
  final Brightness brightness;

  /// Fondo de pantalla, de arriba a la izquierda a abajo a la derecha. Tres
  /// veces el mismo color da un fondo liso.
  final Color backgroundTop;
  final Color backgroundMid;
  final Color backgroundBottom;

  /// Tarjetas y campos.
  final Color surface;

  /// Una capa por encima de [surface]: avisos, tarjetas destacadas.
  final Color surfaceLight;

  /// Hojas inferiores, cola y letra.
  final Color sheet;

  /// Texto e iconos sobre [surface], [sheet] y el fondo. Los tonos apagados se
  /// derivan de él (ver `AppColors.ink`).
  final Color onSurface;

  /// Relleno de botones y elementos activos.
  final Color primary;

  /// Texto e iconos sobre [primary] y [primaryGradient].
  final Color onPrimary;

  /// Acento como TEXTO o icono sobre el fondo: necesita contraste de 4,5:1 con
  /// [surface] y [backgroundTop].
  final Color primaryLight;
  final Color accent;
  final Color accentPink;

  /// Estados activos y barra de tiempo del reproductor.
  final Color playerAccent;
  final List<Color> primaryGradient;

  /// Barra inferior y lateral cuando el tema no dibuja las suyas.
  final Color navigation;

  /// Sombras. En temas claros conviene un tono del fondo y no negro.
  final Color shadow;
  final Color danger;
  final Color warning;
  final Color caution;
  final Color success;

  /// Opacidad mínima del texto apagado. Sobre fondos claros, un 35 % que en
  /// oscuro se lee, desaparece.
  final double mutedFloor;

  const SkinPalette({
    required this.brightness,
    required this.backgroundTop,
    Color? backgroundMid,
    Color? backgroundBottom,
    required this.surface,
    required this.surfaceLight,
    Color? sheet,
    required this.onSurface,
    required this.primary,
    required this.onPrimary,
    required this.primaryLight,
    Color? accent,
    Color? accentPink,
    Color? playerAccent,
    this.primaryGradient = const [],
    Color? navigation,
    this.shadow = const Color(0xFF000000),
    this.danger = const Color(0xFFD03A3A),
    this.warning = const Color(0xFFB4630A),
    this.caution = const Color(0xFF8A6A00),
    this.success = const Color(0xFF2E7D4F),
    this.mutedFloor = 0.62,
  })  : backgroundMid = backgroundMid ?? backgroundTop,
        backgroundBottom = backgroundBottom ?? backgroundTop,
        sheet = sheet ?? surface,
        accent = accent ?? primaryLight,
        accentPink = accentPink ?? primaryLight,
        playerAccent = playerAccent ?? primaryLight,
        navigation = navigation ?? surface;

  bool get isDark => brightness == Brightness.dark;
}

/// Familias tipográficas de un tema (declaradas en `pubspec.yaml`).
@immutable
class SkinTypography {
  /// Todo el texto. null: la del sistema.
  final String? body;

  /// Títulos de pantalla y de sección. null: la misma que [body].
  final String? display;

  const SkinTypography({this.body, this.display});
}
