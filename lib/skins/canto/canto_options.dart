import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/skin_provider.dart';
import '../skin.dart';
import '../skin_options.dart';
import '../skin_palette.dart';

/// Los colores de una pared con su madera y su acento, tal cual la maqueta.
enum CantoWall {
  bruma(0xFFE0E9EE, 0xFF1B2A35, 0xFF4B5C68, 0xFFC3D0D7, 0xFF1B2A35, 0xFFAEBDC6, 0xFFB5391F, 0xFFFFFFFF, 0xFFF8FAFB, 0xFF1B2A35, tone: 0xFF234A6E),
  cielo(0xFFA9CDEA, 0xFF0B1C33, 0xFF2C425E, 0xFFE8492A, 0xFF1C0702, 0xFF7EA9CC, 0xFFFFD426, 0xFF0B1C33, 0xFFF3F8FC, 0xFF0B1C33),
  chicle(0xFFF6B3C5, 0xFF2B0A1B, 0xFF5C2A41, 0xFFA80F35, 0xFFFFF0EE, 0xFFDD8DA5, 0xFF1A37B8, 0xFFFFFFFF, 0xFFFFF2F4, 0xFF2B0A1B),
  pistacho(0xFFC4DCB0, 0xFF12261A, 0xFF36503B, 0xFF14523A, 0xFFF1F7DE, 0xFF9DBB88, 0xFFFF6A3C, 0xFF1C0A04, 0xFFF5F9EC, 0xFF12261A),
  cal(0xFFE9EDEE, 0xFF0E1318, 0xFF47525B, 0xFF1437D1, 0xFFFFFFFF, 0xFFC3CBCF, 0xFFFF5B26, 0xFF1C0A04, 0xFFFFFFFF, 0xFF0E1318),
  taxi(0xFFF7C623, 0xFF17140D, 0xFF4D4010, 0xFF17140D, 0xFFF7C623, 0xFFCF9F0C, 0xFFC3221A, 0xFFFFFFFF, 0xFFFFF5CF, 0xFF17140D),
  botella(0xFF0F2D26, 0xFFE9F2DF, 0xFFA9C4B2, 0xFFF0643A, 0xFF1A0803, 0xFF071A15, 0xFFF5CB45, 0xFF1C1503, 0xFF1B4238, 0xFFE9F2DF),
  noche(0xFF17171B, 0xFFF1EEE6, 0xFFB3B0A8, 0xFFD9D4C6, 0xFF17171B, 0xFF0B0B0D, 0xFFFF6F3D, 0xFF1C0A04, 0xFF2A2A31, 0xFFF1EEE6);

  const CantoWall(this._wall, this._ink, this._ink2, this._board, this._onBoard, this._shade, this._pop, this._onPop,
      this._paper, this._onPaper,
      {int? tone})
      : _tone = tone ?? _ink;

  final int _wall, _ink, _ink2, _board, _onBoard, _shade, _pop, _onPop, _paper, _onPaper, _tone;

  Color get wall => Color(_wall);
  Color get ink => Color(_ink);
  Color get ink2 => Color(_ink2);
  Color get board => Color(_board);
  Color get onBoard => Color(_onBoard);
  Color get denseShade => Color(_shade);
  Color get pop => Color(_pop);
  Color get onPop => Color(_onPop);
  Color get paper => Color(_paper);
  Color get onPaper => Color(_onPaper);
  Color get tone => Color(_tone);
  bool get isDark => wall.computeLuminance() < 0.2;
}

enum CantoDetail { poco, todo }

/// Cómo se guardan los discos en cada estante.
enum CantoStorage { canto, pilas, frente }

enum CantoInside { hojear, lista }

enum CantoHand { funda, cartel }

enum CantoLetter { grotesca, ancha, clarendon, mono }

enum CantoWidthBy { duracion, escuchas, igual }

enum CantoHeightBy { igual, duracion, escuchas }

enum CantoColorBy { suave, funda, estante, escuchas }

enum CantoOrder { mano, artista, titulo, duracion }

enum CantoDensity {
  aire(184, 50, 88),
  amplio(160, 46, 88),
  medio(146, 34, 66),
  apretado(118, 28, 46);

  const CantoDensity(this.height, this.minWidth, this.maxWidth);
  final double height, minWidth, maxWidth;
}

enum CantoReading { baja, sube }

/// Un juego completo de opciones. Lo que el usuario cambie a mano va encima.
enum CantoPreset {
  calma(CantoDetail.poco, CantoWall.bruma, CantoStorage.canto, CantoInside.hojear, CantoHand.funda, CantoLetter.grotesca,
      CantoWidthBy.duracion, CantoHeightBy.igual, CantoColorBy.suave, CantoOrder.mano, CantoDensity.aire, CantoReading.baja),
  penumbra(CantoDetail.poco, CantoWall.noche, CantoStorage.canto, CantoInside.hojear, CantoHand.funda, CantoLetter.grotesca,
      CantoWidthBy.duracion, CantoHeightBy.igual, CantoColorBy.suave, CantoOrder.mano, CantoDensity.aire, CantoReading.baja),
  tienda(CantoDetail.todo, CantoWall.cielo, CantoStorage.canto, CantoInside.hojear, CantoHand.funda, CantoLetter.grotesca,
      CantoWidthBy.duracion, CantoHeightBy.escuchas, CantoColorBy.funda, CantoOrder.mano, CantoDensity.amplio, CantoReading.baja),
  archivo(CantoDetail.todo, CantoWall.cal, CantoStorage.pilas, CantoInside.lista, CantoHand.funda, CantoLetter.mono,
      CantoWidthBy.duracion, CantoHeightBy.igual, CantoColorBy.estante, CantoOrder.artista, CantoDensity.medio, CantoReading.sube),
  sotano(CantoDetail.todo, CantoWall.botella, CantoStorage.frente, CantoInside.hojear, CantoHand.cartel, CantoLetter.ancha,
      CantoWidthBy.duracion, CantoHeightBy.escuchas, CantoColorBy.funda, CantoOrder.mano, CantoDensity.amplio, CantoReading.baja),
  verbena(CantoDetail.todo, CantoWall.taxi, CantoStorage.canto, CantoInside.lista, CantoHand.cartel, CantoLetter.clarendon,
      CantoWidthBy.escuchas, CantoHeightBy.duracion, CantoColorBy.escuchas, CantoOrder.titulo, CantoDensity.apretado, CantoReading.baja);

  const CantoPreset(this.detail, this.wall, this.storage, this.inside, this.hand, this.letter, this.widthBy, this.heightBy,
      this.colorBy, this.order, this.density, this.reading);

  final CantoDetail detail;
  final CantoWall wall;
  final CantoStorage storage;
  final CantoInside inside;
  final CantoHand hand;
  final CantoLetter letter;
  final CantoWidthBy widthBy;
  final CantoHeightBy heightBy;
  final CantoColorBy colorBy;
  final CantoOrder order;
  final CantoDensity density;
  final CantoReading reading;
}

abstract final class CantoKeys {
  static const preset = 'preset', wall = 'wall', detail = 'detail', storage = 'storage', inside = 'inside', hand = 'hand';
  static const letter = 'letter', width = 'width', height = 'height', color = 'color', order = 'order';
  static const density = 'density', reading = 'reading';
}

/// Todo lo elegido, ya resuelto: el juego de base y los cambios encima.
@immutable
class CantoLook {
  CantoLook(SkinOptions o) : this._(o, o.choice(CantoKeys.preset, CantoPreset.values, or: CantoPreset.calma));

  CantoLook._(SkinOptions o, this.preset)
      : wall = o.choice(CantoKeys.wall, CantoWall.values, or: preset.wall),
        detail = o.choice(CantoKeys.detail, CantoDetail.values, or: preset.detail),
        storage = o.choice(CantoKeys.storage, CantoStorage.values, or: preset.storage),
        inside = o.choice(CantoKeys.inside, CantoInside.values, or: preset.inside),
        hand = o.choice(CantoKeys.hand, CantoHand.values, or: preset.hand),
        letter = o.choice(CantoKeys.letter, CantoLetter.values, or: preset.letter),
        widthBy = o.choice(CantoKeys.width, CantoWidthBy.values, or: preset.widthBy),
        heightBy = o.choice(CantoKeys.height, CantoHeightBy.values, or: preset.heightBy),
        colorBy = o.choice(CantoKeys.color, CantoColorBy.values, or: preset.colorBy),
        order = o.choice(CantoKeys.order, CantoOrder.values, or: preset.order),
        density = o.choice(CantoKeys.density, CantoDensity.values, or: preset.density),
        reading = o.choice(CantoKeys.reading, CantoReading.values, or: preset.reading);

  static CantoLook of(BuildContext context) => CantoLook(context.watch<SkinProvider>().optionsOf(SkinId.canto));

  /// Sin suscribirse: para valores iniciales y gestos.
  static CantoLook read(BuildContext context) => CantoLook(context.read<SkinProvider>().optionsOf(SkinId.canto));

  final CantoPreset preset;
  final CantoWall wall;
  final CantoDetail detail;
  final CantoStorage storage;
  final CantoInside inside;
  final CantoHand hand;
  final CantoLetter letter;
  final CantoWidthBy widthBy;
  final CantoHeightBy heightBy;
  final CantoColorBy colorBy;
  final CantoOrder order;
  final CantoDensity density;
  final CantoReading reading;

  bool get calm => detail == CantoDetail.poco;
  bool get needsPlays =>
      widthBy == CantoWidthBy.escuchas || heightBy == CantoHeightBy.escuchas || colorBy == CantoColorBy.escuchas;

  Color get ink => wall.ink;
  Color get ink2 => wall.ink2;
  Color get pop => wall.pop;
  Color get onPop => wall.onPop;
  Color get paper => wall.paper;

  /// La tabla fina y las líneas.
  Color get line => calm ? _mix(.24) : wall.denseShade;
  Color get bar => _mix(.38);
  Color get barSoft => _mix(.15);
  Color _mix(double t) => Color.lerp(wall.wall, wall.tone, t)!;

  /// [CantoWall.pop] como texto: en casi todas las paredes no contrasta.
  Color get popText => readable(pop, wall.wall, wall.paper) ? pop : ink;

  /// Tonos tranquilos de los lomos, con la tinta que mejor se lee encima.
  List<(Color, Color)> get softTones => [
        for (final c in [Color.lerp(wall.wall, wall.paper, .85)!, _mix(.12), _mix(.26), _mix(.86)])
          (c, contrast(c, ink) >= contrast(c, wall.wall) ? ink : wall.wall),
      ];

  String get bodyFamily => letter == CantoLetter.mono ? 'Canto Martian' : 'Canto Archivo';
  String get displayFamily => switch (letter) {
        CantoLetter.grotesca => 'Canto Archivo',
        CantoLetter.ancha => 'Canto Anybody',
        CantoLetter.clarendon => 'Canto Besley',
        CantoLetter.mono => 'Canto Martian',
      };

  SkinPalette get palette => SkinPalette(
        brightness: wall.isDark ? Brightness.dark : Brightness.light,
        backgroundTop: wall.wall,
        surface: wall.paper,
        surfaceLight: Color.lerp(wall.paper, wall.tone, .1)!,
        onSurface: ink,
        primary: pop,
        onPrimary: onPop,
        primaryLight: popText,
        accent: popText,
        accentPink: popText,
        playerAccent: popText,
        navigation: wall.wall,
        shadow: wall.isDark ? Colors.black : _mix(.6),
        danger: wall.isDark ? const Color(0xFFFF8A75) : const Color(0xFF9B1C1C),
        warning: wall.isDark ? const Color(0xFFF2B65A) : const Color(0xFF6B3A00),
        caution: wall.isDark ? const Color(0xFFE8CE63) : const Color(0xFF574300),
        success: wall.isDark ? const Color(0xFF8FD6A4) : const Color(0xFF14532D),
        mutedFloor: .8,
      );
}

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
}

bool readable(Color text, Color on, Color alsoOn) => contrast(text, on) >= 4.5 && contrast(text, alsoOn) >= 4.5;
