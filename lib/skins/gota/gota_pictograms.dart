import 'package:flutter/material.dart';

import 'gota_path.dart';
import 'gota_strings.dart';
import '../skin_strings.dart';

/// Siluetas de playlist (100x100). [ink] es la silueta; [cut] y [cutLines], lo
/// que se cala con el color del círculo; [lines], trazos de tinta de 4,5.
enum GotaPictogram {
  bus(
    GotaStrings.picBus,
    0,
    ink: 'M27 34C27 25 33 22 50 22C67 22 73 25 73 34V69C73 72 71 74 69 74V79C69 83 60 83 60 79V74H40V79C40 83 31 83 31 79V74C29 74 27 72 27 69Z'
        'M21 42C18 42 18 54 21 54H24V42ZM79 42C82 42 82 54 79 54H76V42Z',
    cut: 'M33 37C33 34 34 33 37 33H63C66 33 67 34 67 37V51C67 53 66 54 64 54H36C34 54 33 53 33 51Z'
        'M33.4 64A3.6 3.6 0 1 1 40.6 64A3.6 3.6 0 1 1 33.4 64ZM59.4 64A3.6 3.6 0 1 1 66.6 64A3.6 3.6 0 1 1 59.4 64Z',
  ),
  olla(
    GotaStrings.picPot,
    1,
    ink: 'M26 47H74V66C74 75 68 79 60 79H40C32 79 26 75 26 66ZM16 51C16 47 19 47 23 47V58C18 58 16 56 16 51Z'
        'M84 51C84 47 81 47 77 47V58C82 58 84 56 84 51ZM28 42C30 35 39 32 45 32C45 25 55 25 55 32C61 32 70 35 72 42Z',
    cutLines: 'M34 56V64',
  ),
  cronometro(
    GotaStrings.picTimer,
    2,
    ink: 'M23 55A27 27 0 1 1 77 55A27 27 0 1 1 23 55ZM43 17H57C61 17 61 25 57 25H54V30H46V25H43C39 25 39 17 43 17Z'
        'M74 28L80 34C83 37 79 41 76 38L70 32C67 29 71 25 74 28Z',
    cut: 'M31 55A19 19 0 1 1 69 55A19 19 0 1 1 31 55Z',
    top: 'M50 55V38A17 17 0 0 1 66.5 59ZM46 55A4 4 0 1 1 54 55A4 4 0 1 1 46 55Z',
  ),
  radio(
    GotaStrings.picRadio,
    2,
    ink: 'M22 44C22 38 25 36 30 36H70C75 36 78 38 78 44V69C78 74 75 77 70 77H30C25 77 22 74 22 69Z',
    lines: 'M33 36L66 20',
    cut: 'M27.5 57A11.5 11.5 0 1 1 50.5 57A11.5 11.5 0 1 1 27.5 57ZM64 67A4 4 0 1 1 72 67A4 4 0 1 1 64 67Z',
    cutLines: 'M58 47H70M58 56H70',
    top: 'M34 57A5 5 0 1 1 44 57A5 5 0 1 1 34 57Z',
  ),
  lapiz(
    GotaStrings.picPencil,
    0,
    ink: 'M22 78L27 60L62 25C66 21 71 22 75 26C79 30 79 34 75 38L40 73Z',
    cutLines: 'M56 32L68 44M29 62L38 71',
  ),
  luna(
    GotaStrings.picMoon,
    1,
    ink: 'M57 20C38 22 25 36 25 52C25 68 38 80 54 80C65 80 74 75 79 66C62 70 46 60 46 43C46 33 50 25 57 20Z'
        'M69 27C70 35 72 37 80 38C72 39 70 41 69 49C68 41 66 39 58 38C66 37 68 35 69 27Z',
  ),
  sol(
    GotaStrings.picSun,
    1,
    ink: 'M33 50A17 17 0 1 1 67 50A17 17 0 1 1 33 50Z',
    lines: 'M50 17V24M50 76V83M17 50H24M76 50H83M26.7 26.7L31.6 31.6M68.4 68.4L73.3 73.3M26.7 73.3L31.6 68.4M68.4 31.6L73.3 26.7',
  ),
  taza(
    GotaStrings.picCup,
    2,
    ink: 'M24 42H68V62C68 72 61 78 52 78H40C31 78 24 72 24 62Z',
    lines: 'M68 48H72C81 48 81 64 72 64H67M38 34C34 29 42 26 38 20M52 34C48 29 56 26 52 20',
  ),
  paraguas(
    GotaStrings.picUmbrella,
    0,
    ink: 'M18 52C18 14 82 14 82 52C77 46 70 46 66 52C62 46 54 46 50 52C46 46 38 46 34 52C30 46 23 46 18 52Z',
    lines: 'M50 50V73C50 82 37 82 37 73M50 18V23',
  ),
  hoja(
    GotaStrings.picLeaf,
    0,
    ink: 'M24 72C16 40 40 22 78 24C82 60 64 84 34 74Z',
    cutLines: 'M34 68C42 54 52 45 65 37M44 55V43M53 47L66 50',
    lines: 'M33 69L23 80',
  ),
  corazon(
    GotaStrings.picHeart,
    1,
    ink: 'M50 78C22 60 16 46 21 34C27 21 43 22 50 35C57 22 73 21 79 34C84 46 78 60 50 78Z',
    cutLines: 'M30 41C31 36 34 34 38 34',
  ),
  pez(
    GotaStrings.picFish,
    2,
    ink: 'M16 50C27 30 50 28 65 46L82 34C78 45 78 55 82 66L65 54C50 72 27 70 16 50Z',
    cut: 'M29 47A3.6 3.6 0 1 1 36.2 47A3.6 3.6 0 1 1 29 47Z',
    cutLines: 'M46 39C51 46 51 54 46 61',
  ),
  casete(
    GotaStrings.picCassette,
    1,
    ink: 'M19 34C19 30 21 28 25 28H75C79 28 81 30 81 34V67C81 71 79 73 75 73H25C21 73 19 71 19 67Z',
    cut: 'M30 38H70C73 38 74 39 74 42V54C74 57 73 58 70 58H30C27 58 26 57 26 54V42C26 39 27 38 30 38ZM36 73L40 65H60L64 73Z',
    top: 'M32 48A5.5 5.5 0 1 1 43 48A5.5 5.5 0 1 1 32 48ZM57 48A5.5 5.5 0 1 1 68 48A5.5 5.5 0 1 1 57 48Z',
  ),
  barco(
    GotaStrings.picBoat,
    0,
    ink: 'M47 20V54H24C28 40 36 28 47 20ZM53 28C64 34 71 43 74 54H53ZM18 60H82C79 72 71 79 62 79H38C29 79 21 72 18 60Z',
  ),
  cactus(
    GotaStrings.picCactus,
    2,
    ink: 'M42 30C42 19 58 19 58 30V58H62C65 58 66 57 66 54V45C66 39 75 39 75 45V56C75 63 71 67 64 67H58V80H42V60H36C29 60 25 56 25 49V40C25 34 34 34 34 40V47C34 50 35 51 38 51H42Z',
    cutLines: 'M50 31V38M50 47V54M50 63V70',
  ),
  bombilla(
    GotaStrings.picBulb,
    1,
    ink: 'M40 66C40 58 28 54 28 40C28 14 72 14 72 40C72 54 60 58 60 66ZM40 70H60V75C60 83 40 83 40 75Z',
    cutLines: 'M42 42L47 47L53 42L58 47M47 47V60',
  ),
  gato(
    GotaStrings.picCat,
    0,
    ink: 'M24 24L39 33C46 31 54 31 61 33L76 24C79 36 80 46 79 54C78 70 65 78 50 78C35 78 22 70 21 54C20 46 21 36 24 24Z',
    cut: 'M34 51A4 5 0 1 1 42 51A4 5 0 1 1 34 51ZM58 51A4 5 0 1 1 66 51A4 5 0 1 1 58 51ZM46 60H54L50 65Z',
  ),
  rayo(
    GotaStrings.picBolt,
    2,
    ink: 'M56 16L25 55C23 58 24 60 27 60H45L39 82C38 86 42 87 44 84L75 45C77 42 76 40 73 40H56L61 19C62 15 58 13 56 16Z',
  );

  const GotaPictogram(this.label, this.tone,
      {required this.ink, this.cut, this.lines, this.cutLines, this.top});

  final SkinText label;

  /// 0 suave, 1 acento, 2 claro.
  final int tone;
  final String ink;
  final String? cut;
  final String? lines;
  final String? cutLines;
  final String? top;

  /// El que le toca a una playlist mientras nadie elija otro: siempre el mismo.
  static GotaPictogram forId(String id) {
    var hash = 0x811C9DC5;
    for (final unit in id.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    return values[(hash ^ (hash >> 15)) % values.length];
  }
}

class GotaPictogramPainter extends CustomPainter {
  const GotaPictogramPainter(this.pictogram, this.ink, this.ground);
  final GotaPictogram pictogram;
  final Color ink;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    void fill(String? d, Color color) {
      if (d != null) canvas.drawPath(gotaPath(d), Paint()..color = color);
    }

    void stroke(String? d, Color color, double width) {
      if (d == null) return;
      canvas.drawPath(
        gotaPath(d),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    stroke(pictogram.lines, ink, 4.6);
    fill(pictogram.ink, ink);
    fill(pictogram.cut, ground);
    stroke(pictogram.cutLines, ground, 4);
    fill(pictogram.top, ink);
  }

  @override
  bool shouldRepaint(GotaPictogramPainter old) =>
      old.pictogram != pictogram || old.ink != ink || old.ground != ground;
}
