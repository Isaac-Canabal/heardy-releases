import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/skin_provider.dart';
import '../skin_options.dart';
import '../skin_palette.dart';
import 'rack_layout.dart';

const String kRackBody = 'Bastidor Archivo';
const String kRackNarrow = 'Bastidor Archivo Narrow';

// Se guardan por nombre en las opciones del tema.
enum RackMaterial { enamel, graphite, rust, cobalt, chalk }

enum RackKeys { solid, flat, round }

enum RackJoint { apart, joined }

enum RackDensity { compact, normal, wide }

enum RackLabels { all, few }

enum RackSelector { rotary, slider }

enum RackShelf { plates, list }

/// Un mando giratorio completo: lo que cambia al elegir un montaje.
class RackPreset {
  final RackMaterial material;
  final RackKeys keys;
  final RackJoint joint;
  final RackDensity density;
  final RackLabels labels;
  final RackSelector selector;
  final RackShelf shelf;
  const RackPreset(this.material, this.keys, this.joint, this.density, this.labels, this.selector, this.shelf);
}

const Map<RackBank, RackPreset> kRackPresets = {
  RackBank.diario: RackPreset(RackMaterial.enamel, RackKeys.solid, RackJoint.apart, RackDensity.normal,
      RackLabels.all, RackSelector.rotary, RackShelf.plates),
  RackBank.letra: RackPreset(RackMaterial.rust, RackKeys.flat, RackJoint.joined, RackDensity.normal,
      RackLabels.few, RackSelector.rotary, RackShelf.list),
  RackBank.estudio: RackPreset(RackMaterial.graphite, RackKeys.round, RackJoint.apart, RackDensity.compact,
      RackLabels.all, RackSelector.slider, RackShelf.plates),
  RackBank.calma: RackPreset(RackMaterial.chalk, RackKeys.flat, RackJoint.joined, RackDensity.wide,
      RackLabels.few, RackSelector.slider, RackShelf.list),
};

/// La pintura de cada material. Sobre [plate] y [chassis] se escribe con [ink];
/// en los huecos oscuros ([well]), con [wellInk].
class RackPaint {
  final bool dark;
  final Color wall, chassis, plate, ink, ink2, line, light;
  final Color well, wellInk, wellInk2, lamp;
  final Color signal, onSignal, signalLip;
  final Color key, keyInk, keyLip;
  final Color label, onLabel, focus;

  /// Aguja y trazos sobre chapa: el color de señal, o la lámpara donde la señal
  /// no se distinguiría.
  final Color needle;

  /// Un acento legible (AA) como texto sobre chapa y chasis.
  final Color accentText;
  final Color danger, warning, caution, success;

  const RackPaint({
    this.dark = true,
    required this.wall,
    required this.chassis,
    required this.plate,
    required this.ink,
    required this.ink2,
    required this.line,
    required this.light,
    required this.well,
    required this.wellInk,
    required this.wellInk2,
    required this.lamp,
    required this.signal,
    required this.onSignal,
    required this.signalLip,
    required this.key,
    required this.keyInk,
    required this.keyLip,
    required this.label,
    required this.onLabel,
    required this.focus,
    required this.needle,
    required this.accentText,
    required this.danger,
    required this.warning,
    required this.caution,
    required this.success,
  });
}

const Map<RackMaterial, RackPaint> kRackPaints = {
  RackMaterial.enamel: RackPaint(
    dark: false,
    wall: Color(0xFF596E62), chassis: Color(0xFF8DA595), plate: Color(0xFFAEC0AE),
    ink: Color(0xFF111A15), ink2: Color(0xFF2C3A32), line: Color(0xFF5F7768), light: Color(0xFFC6D4C4),
    well: Color(0xFF16211B), wellInk: Color(0xFFEEF3E1), wellInk2: Color(0xFFA9B8A9), lamp: Color(0xFFFFC72E),
    signal: Color(0xFFC4261A), onSignal: Color(0xFFFFFFFF), signalLip: Color(0xFF741209),
    key: Color(0xFFE2E9DA), keyInk: Color(0xFF111A15), keyLip: Color(0xFF5D7365),
    label: Color(0xFFF3F3E4), onLabel: Color(0xFF111A15), focus: Color(0xFF111A15),
    needle: Color(0xFFC4261A), accentText: Color(0xFF6B0E07),
    danger: Color(0xFF6B0E07), warning: Color(0xFF4A2E00), caution: Color(0xFF433400), success: Color(0xFF0B3A20),
  ),
  RackMaterial.graphite: RackPaint(
    wall: Color(0xFF121413), chassis: Color(0xFF1D201F), plate: Color(0xFF303433),
    ink: Color(0xFFF1F2EB), ink2: Color(0xFFB9BFB8), line: Color(0xFF101211), light: Color(0xFF434846),
    well: Color(0xFF131514), wellInk: Color(0xFFF1F2EB), wellInk2: Color(0xFFA8AFA8), lamp: Color(0xFFE4DE3C),
    signal: Color(0xFFE4DE3C), onSignal: Color(0xFF17180C), signalLip: Color(0xFF8C871A),
    key: Color(0xFF4A504D), keyInk: Color(0xFFF6F7F0), keyLip: Color(0xFF121413),
    label: Color(0xFFDADCD0), onLabel: Color(0xFF17180C), focus: Color(0xFFF1F2EB),
    needle: Color(0xFFE4DE3C), accentText: Color(0xFFE4DE3C),
    danger: Color(0xFFFF8A80), warning: Color(0xFFFFB866), caution: Color(0xFFE4DE3C), success: Color(0xFF8FD3A5),
  ),
  RackMaterial.rust: RackPaint(
    wall: Color(0xFF431309), chassis: Color(0xFF662013), plate: Color(0xFF86301F),
    ink: Color(0xFFFFF1E2), ink2: Color(0xFFF6CFBC), line: Color(0xFF4C150B), light: Color(0xFF964030),
    well: Color(0xFF270C07), wellInk: Color(0xFFFFEBD6), wellInk2: Color(0xFFD9A995), lamp: Color(0xFFFFCD57),
    signal: Color(0xFFFFCD57), onSignal: Color(0xFF270C07), signalLip: Color(0xFFB07F1B),
    key: Color(0xFFF1DDC8), keyInk: Color(0xFF270C07), keyLip: Color(0xFF451208),
    label: Color(0xFFF1DDC8), onLabel: Color(0xFF270C07), focus: Color(0xFFFFF1E2),
    needle: Color(0xFFA32410), accentText: Color(0xFFFFCD57),
    danger: Color(0xFFFFC2B5), warning: Color(0xFFFFD9A0), caution: Color(0xFFFFCD57), success: Color(0xFFBDE8B8),
  ),
  RackMaterial.cobalt: RackPaint(
    wall: Color(0xFF0D1F57), chassis: Color(0xFF142F7C), plate: Color(0xFF1F45AA),
    ink: Color(0xFFF7F8FF), ink2: Color(0xFFCBD6FA), line: Color(0xFF0E2260), light: Color(0xFF3055BA),
    well: Color(0xFF0A1740), wellInk: Color(0xFFF0F4FF), wellInk2: Color(0xFFA9B8E8), lamp: Color(0xFFFFD23F),
    signal: Color(0xFFFF6A3D), onSignal: Color(0xFF1E0A03), signalLip: Color(0xFFA6350F),
    key: Color(0xFFE9EDF7), keyInk: Color(0xFF0A1740), keyLip: Color(0xFF0C1D55),
    label: Color(0xFFF4F2E7), onLabel: Color(0xFF0A1740), focus: Color(0xFFF7F8FF),
    needle: Color(0xFFC2380F), accentText: Color(0xFFFFD23F),
    danger: Color(0xFFFFC4BC), warning: Color(0xFFFFD9A0), caution: Color(0xFFFFD23F), success: Color(0xFFA8EBC0),
  ),
  RackMaterial.chalk: RackPaint(
    dark: false,
    wall: Color(0xFFAEB7B4), chassis: Color(0xFFD2D8D5), plate: Color(0xFFE9EDEA),
    ink: Color(0xFF13181A), ink2: Color(0xFF47514F), line: Color(0xFFB2BBB8), light: Color(0xFFFBFCFB),
    well: Color(0xFFF7F9F8), wellInk: Color(0xFF13181A), wellInk2: Color(0xFF4F5957), lamp: Color(0xFF1B3FCC),
    signal: Color(0xFF1B3FCC), onSignal: Color(0xFFFFFFFF), signalLip: Color(0xFF0E2273),
    key: Color(0xFFFBFCFB), keyInk: Color(0xFF13181A), keyLip: Color(0xFF9BA5A2),
    label: Color(0xFFFFFFFF), onLabel: Color(0xFF13181A), focus: Color(0xFF1B3FCC),
    needle: Color(0xFF1B3FCC), accentText: Color(0xFF1B3FCC),
    danger: Color(0xFFA81A1A), warning: Color(0xFF7A4300), caution: Color(0xFF5F4A00), success: Color(0xFF1B5E38),
  ),
};

/// El aspecto elegido: pintura, medidas y formas de los mandos.
class RackLook {
  final RackMaterial material;
  final RackKeys keys;
  final RackJoint joint;
  final RackDensity density;
  final RackLabels labels;
  final RackSelector selector;
  final RackShelf shelf;
  final RackPaint paint;

  const RackLook._(this.material, this.keys, this.joint, this.density, this.labels, this.selector, this.shelf,
      this.paint);

  factory RackLook.from(SkinOptions o) {
    final material = o.choice('material', RackMaterial.values, or: RackMaterial.enamel);
    return RackLook._(
      material,
      o.choice('keys', RackKeys.values, or: RackKeys.solid),
      o.choice('joint', RackJoint.values, or: RackJoint.apart),
      o.choice('density', RackDensity.values, or: RackDensity.normal),
      o.choice('labels', RackLabels.values, or: RackLabels.all),
      o.choice('selector', RackSelector.values, or: RackSelector.rotary),
      o.choice('shelf', RackShelf.values, or: RackShelf.plates),
      kRackPaints[material]!,
    );
  }

  /// Sigue al tema activo; en una pantalla suelta, los valores de fábrica.
  static RackLook of(BuildContext context) =>
      RackLook.from(context.watch<SkinProvider?>()?.options ?? const SkinOptions());

  /// La pintura sin suscribirse: para menús y diálogos que se abren al pulsar.
  static RackPaint paintNow(BuildContext context) =>
      RackLook.from(context.read<SkinProvider?>()?.options ?? const SkinOptions()).paint;

  /// Alto de una fila de la rejilla.
  double get unit => switch (density) {
        RackDensity.compact => 50,
        RackDensity.normal => 58,
        RackDensity.wide => 68,
      };
  bool get joined => joint == RackJoint.joined;
  double get gap => joined
      ? 2
      : switch (density) { RackDensity.compact => 4, RackDensity.normal => 6, RackDensity.wide => 8 };
  double get margin => switch (density) {
        RackDensity.compact => 8,
        RackDensity.normal => 10,
        RackDensity.wide => 14,
      };
  double get radius => joined ? 0 : 3;
  bool get showLabels => labels == RackLabels.all;

  SkinPalette get palette => SkinPalette(
        brightness: paint.dark ? Brightness.dark : Brightness.light,
        backgroundTop: paint.chassis,
        surface: paint.plate,
        surfaceLight: paint.light,
        onSurface: paint.ink,
        primary: paint.signal,
        onPrimary: paint.onSignal,
        primaryLight: paint.accentText,
        navigation: paint.chassis,
        shadow: const Color(0xFF000000),
        danger: paint.danger,
        warning: paint.warning,
        caution: paint.caution,
        success: paint.success,
        mutedFloor: 0.82,
      );
}

/// Los estilos de letra del aparato.
abstract final class RackType {
  static TextStyle title(Color color, {double size = 26}) => TextStyle(
      fontFamily: kRackNarrow, fontWeight: FontWeight.w800, fontSize: size, height: 1.05, color: color);
  static TextStyle row(Color color, {double size = 17}) => TextStyle(
      fontFamily: kRackNarrow, fontWeight: FontWeight.w600, fontSize: size, height: 1.15, color: color);
  static TextStyle body(Color color, {double size = 14, FontWeight weight = FontWeight.w400}) => TextStyle(
      fontFamily: kRackBody, fontWeight: weight, fontSize: size, height: 1.25, color: color);
  static TextStyle label(Color color, {double size = 12}) => TextStyle(
      fontFamily: kRackBody, fontWeight: FontWeight.w600, fontSize: size, height: 1.15, color: color);
  static TextStyle digits(Color color, {double size = 14, FontWeight weight = FontWeight.w600}) => TextStyle(
      fontFamily: kRackBody,
      fontWeight: weight,
      fontSize: size,
      height: 1.1,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()]);
}
