import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/skin_provider.dart';
import '../skin.dart';
import '../skin_options.dart';
import '../skin_palette.dart';

/// Las cuatro tintas. [ink] y [accent] son fijos; el resto depende del fondo.
enum GotaInk {
  berenjena(Color(0xFF1C1630), Color(0xFFFFB27D), Color(0xFFFDE7B8), Color(0xFFD4642A), Color(0xFFB04A14),
      Color(0xFF15111F), Color(0xFF241C3B), Color(0xFF6F5FA8)),
  petroleo(Color(0xFF06282F), Color(0xFFFF9D86), Color(0xFFCDEEE2), Color(0xFFD8553C), Color(0xFFB53E27),
      Color(0xFF06181C), Color(0xFF0D2D35), Color(0xFF2A7280)),
  vino(Color(0xFF370D20), Color(0xFFFF9FB0), Color(0xFFFFE0C9), Color(0xFFD4466A), Color(0xFFB92F54),
      Color(0xFF1B0810), Color(0xFF351122), Color(0xFFA34668)),
  musgo(Color(0xFF16291C), Color(0xFFC7DE6A), Color(0xFFE6EFC9), Color(0xFF6B8A1E), Color(0xFF506A12),
      Color(0xFF0B160F), Color(0xFF182C1E), Color(0xFF3C754C));

  const GotaInk(this.ink, this.accent, this.soft, this.mark, this.markText, this.night, this.nightZone, this.nightInk);

  final Color ink;
  final Color accent;
  final Color soft;

  /// Señales sobre papel (selección, progreso) y su versión legible como texto.
  final Color mark;
  final Color markText;
  final Color night;
  final Color nightZone;
  final Color nightInk;
}

enum GotaBackground { papel, mitad, noche }

/// Claves de las opciones guardadas.
abstract final class GotaOptions {
  static const ink = 'tinta';
  static const background = 'fondo';
  static const character = 'gota';

  /// Mapa `id de playlist` → nombre de pictograma, o [coverChoice].
  static const icons = 'iconos';
  static const covers = 'caratulas';
  static const coverChoice = 'caratula';
}

/// Los colores ya resueltos para una tinta y un fondo.
@immutable
class GotaTones {
  const GotaTones._({
    required this.source,
    required this.background,
    required this.character,
    required this.paper,
    required this.text,
    required this.ink,
    required this.zone,
    required this.onZone,
    required this.mark,
    required this.markText,
  });

  factory GotaTones.resolve(SkinOptions options) {
    final ink = options.choice(GotaOptions.ink, GotaInk.values, or: GotaInk.berenjena);
    final background = options.choice(GotaOptions.background, GotaBackground.values, or: GotaBackground.mitad);
    final character = options.flag(GotaOptions.character, or: true);
    final night = background == GotaBackground.noche;
    return GotaTones._(
      source: ink,
      background: background,
      character: character,
      paper: night ? ink.night : Colors.white,
      text: night ? Colors.white : ink.ink,
      ink: night ? ink.nightInk : ink.ink,
      zone: switch (background) {
        GotaBackground.papel => Colors.white,
        GotaBackground.mitad => ink.ink,
        GotaBackground.noche => ink.nightZone,
      },
      onZone: background == GotaBackground.papel ? ink.ink : Colors.white,
      mark: night ? ink.accent : ink.mark,
      markText: night ? ink.accent : ink.markText,
    );
  }

  /// Los del tema activo; quien los lee se redibuja al cambiar las opciones.
  static GotaTones of(BuildContext context) => GotaTones.resolve(
        context.select<SkinProvider, SkinOptions>((s) => s.optionsOf(SkinId.gota)),
      );

  final GotaInk source;
  final GotaBackground background;
  final bool character;

  final Color paper;
  final Color text;

  /// Relleno de tinta: barras, filas activas, el cuerpo de Gota. Encima, blanco.
  final Color ink;

  /// Cabeceras.
  final Color zone;
  final Color onZone;
  final Color mark;
  final Color markText;

  Color get accent => source.accent;
  Color get soft => source.soft;
  Color get eye => Colors.white;

  /// Texto e iconos sobre [accent] y [soft]: la tinta oscura, también de noche.
  Color get onAccent => source.ink;
  Color get muted => Color.lerp(paper, text, 0.74)!;
  Color get onZoneMuted => Color.lerp(zone, onZone, 0.78)!;
  Color get line => Color.lerp(paper, text, 0.24)!;
  Color get veil => source.ink.withValues(alpha: 0.62);
  bool get isNight => background == GotaBackground.noche;

  /// La zona de cabecera se distingue del papel (y de ella cuelga la tinta).
  bool get zoneIsDark => background != GotaBackground.papel;

  SkinPalette get palette => SkinPalette(
        brightness: isNight ? Brightness.dark : Brightness.light,
        backgroundTop: paper,
        surface: isNight ? source.nightZone : Colors.white,
        surfaceLight: isNight ? Color.lerp(source.nightZone, Colors.white, 0.08)! : Color.lerp(Colors.white, source.soft, 0.45)!,
        sheet: isNight ? source.nightZone : Colors.white,
        onSurface: text,
        // De noche la tinta clara: así el texto sobre ella (blanco) también se
        // lee en las hojas compartidas que pintan `onPrimary` sobre la tarjeta.
        primary: isNight ? source.nightInk : source.accent,
        onPrimary: isNight ? Colors.white : source.ink,
        primaryLight: markText,
        accent: markText,
        accentPink: markText,
        playerAccent: markText,
        primaryGradient: isNight ? [source.nightInk, source.nightInk] : [source.accent, source.accent],
        navigation: paper,
        shadow: isNight ? Colors.black : source.ink,
        danger: isNight ? const Color(0xFFFF8A80) : const Color(0xFFB3261E),
        warning: isNight ? const Color(0xFFFFB74D) : const Color(0xFF9A5200),
        caution: isNight ? const Color(0xFFFFD54F) : const Color(0xFF7A5D00),
        success: isNight ? const Color(0xFF81C995) : const Color(0xFF2A7048),
        mutedFloor: 0.7,
      );

  @override
  bool operator ==(Object other) =>
      other is GotaTones &&
      other.source == source &&
      other.background == background &&
      other.character == character;

  @override
  int get hashCode => Object.hash(source, background, character);
}

abstract final class GotaType {
  static const body = 'Gota Nunito';
  static const display = 'Gota Nunito Titulos';

  static TextStyle title(double size, Color color) => TextStyle(
        fontFamily: display,
        fontWeight: FontWeight.w900,
        fontSize: size,
        height: 1.08,
        letterSpacing: size * -0.025,
        color: color,
      );

  static TextStyle heading(double size, Color color) => TextStyle(
        fontFamily: body,
        fontWeight: FontWeight.w900,
        fontSize: size,
        height: 1.15,
        letterSpacing: size * -0.015,
        color: color,
      );

  static TextStyle strong(double size, Color color) =>
      TextStyle(fontFamily: body, fontWeight: FontWeight.w800, fontSize: size, height: 1.25, color: color);

  static TextStyle text(double size, Color color) =>
      TextStyle(fontFamily: body, fontWeight: FontWeight.w600, fontSize: size, height: 1.35, color: color);

  static TextStyle figures(TextStyle style) =>
      style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
