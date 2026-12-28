import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'sumi_art.dart';
import 'sumi_look.dart';

SumiInks sumiInksFor(SumiPaper paper, SumiEarth earth) => SumiInks(
      ink: sumiInk,
      cut: sumiCut,
      field: paper.of(earth).field,
      sun: paper.of(earth).sun,
      seal: paper.seal,
    );

/// Láminas ya impresas: una estampa son miles de vértices, y el sol se mueve
/// entre dos capas varias veces por segundo.
class _PlateCache {
  static const _maxBytes = 56 << 20;
  static final LinkedHashMap<Object, ui.Image> _images = LinkedHashMap();
  static int _bytes = 0;

  static int _size(ui.Image i) => i.width * i.height * 4;

  static ui.Image? get(Object key) {
    final image = _images.remove(key);
    if (image != null) _images[key] = image;
    return image?.clone();
  }

  static Future<ui.Image> print(Object key, Size size, double ratio, void Function(Canvas, Size) paint) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(ratio);
    paint(canvas, size);
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      math.max(1, (size.width * ratio).ceil()),
      math.max(1, (size.height * ratio).ceil()),
    );
    picture.dispose();
    final old = _images.remove(key);
    if (old != null) {
      _bytes -= _size(old);
      old.dispose();
    }
    _images[key] = image;
    _bytes += _size(image);
    while (_bytes > _maxBytes && _images.length > 1) {
      final oldest = _images.remove(_images.keys.first)!;
      _bytes -= _size(oldest);
      oldest.dispose();
    }
    return image.clone();
  }
}

/// Capa estática: pinta en vectores hasta que la imagen está lista.
class SumiPlateLayer extends StatefulWidget {
  /// Todo lo que cambia el dibujo, salvo el tamaño.
  final Object plate;
  final void Function(SumiArt art, Canvas canvas, Size size) paint;

  const SumiPlateLayer({super.key, required this.plate, required this.paint});

  @override
  State<SumiPlateLayer> createState() => _SumiPlateLayerState();
}

class _SumiPlateLayerState extends State<SumiPlateLayer> {
  ui.Image? _image;
  Object? _key;

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  void _ensure(SumiArt art, Size size, double ratio) {
    if (size.isEmpty || !size.isFinite) return;
    final key = (widget.plate, size.width.round(), size.height.round(), ratio);
    if (key == _key) return;
    _key = key;
    _image?.dispose();
    _image = _PlateCache.get(key);
    if (_image != null) return;
    _PlateCache.print(key, size, ratio, (c, s) => widget.paint(art, c, s)).then((image) {
      if (!mounted || _key != key) return image.dispose();
      setState(() => _image = image);
    }, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final ratio = math.min(MediaQuery.devicePixelRatioOf(context), 3.0);
    return RepaintBoundary(
      child: ValueListenableBuilder<SumiArt?>(
        valueListenable: SumiArt.ready,
        builder: (context, art, _) {
          if (art == null) return const SizedBox.expand();
          return LayoutBuilder(builder: (context, box) {
            final size = box.biggest;
            _ensure(art, size, size.longestSide * ratio > 2200 ? 2200 / size.longestSide : ratio);
            return CustomPaint(
              size: size,
              painter: _PlatePainter(art, _image, widget.plate, widget.paint),
            );
          });
        },
      ),
    );
  }
}

class _PlatePainter extends CustomPainter {
  final SumiArt art;
  final ui.Image? image;
  final Object plate;
  final void Function(SumiArt, Canvas, Size) draw;
  _PlatePainter(this.art, this.image, this.plate, this.draw);

  @override
  void paint(Canvas canvas, Size size) {
    final image = this.image;
    if (image == null) {
      canvas
        ..save()
        ..clipRect(Offset.zero & size);
      draw(art, canvas, size);
      canvas.restore();
      return;
    }
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_PlatePainter old) => old.image != image || old.plate != plate;
}

/// Marco de la lámina (400 x 440) dentro del campo: centrada y apoyada abajo.
Rect sumiPrintRect(Size field, {EdgeInsets inset = EdgeInsets.zero, Alignment alignment = Alignment.bottomCenter}) {
  final box = inset.deflateRect(Offset.zero & field);
  final scale = math.max(0.0, math.min(box.width / 400, box.height / 440));
  return alignment.inscribe(Size(400 * scale, 440 * scale), box);
}

/// Una estampa impresa sobre todo su campo. Con [progress] el sol cruza la
/// lámina; sin él queda en su sitio.
class SumiPrint extends StatelessWidget {
  final String print;
  final SumiEarth earth;
  final SumiLook look;
  final EdgeInsets inset;
  final Alignment alignment;
  final Listenable? tick;
  final double Function()? progress;

  const SumiPrint({
    super.key,
    required this.print,
    required this.earth,
    required this.look,
    this.inset = EdgeInsets.zero,
    this.alignment = Alignment.bottomCenter,
    this.tick,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final inks = sumiInksFor(look.paper, earth);
    final season = look.season.name;
    void frame(Canvas canvas, Size size, VoidCallback draw) {
      final rect = sumiPrintRect(size, inset: inset, alignment: alignment);
      canvas
        ..save()
        ..translate(rect.left, rect.top)
        ..scale(rect.width / 400);
      draw();
      canvas.restore();
    }

    final moving = progress != null;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: moving
            ? Stack(fit: StackFit.expand, children: [
                SumiPlateLayer(
                  plate: ('fondo', print, inks, inset, alignment),
                  paint: (art, c, s) => frame(c, s, () => art.paint(c, 'fondo/$print', inks)),
                ),
                RepaintBoundary(
                  child: ClipRect(
                    child: CustomPaint(
                      painter: _SunPainter(tick, progress!, (art, c, s, t) {
                        frame(c, s, () => art.paintSun(c, print, inks, progress: t));
                      }, (print, inks, inset, alignment)),
                    ),
                  ),
                ),
                SumiPlateLayer(
                  plate: ('frente', print, season, inks, inset, alignment),
                  paint: (art, c, s) => frame(c, s, () => art.paintFront(c, print, season, inks)),
                ),
              ])
            : SumiPlateLayer(
                plate: ('todo', print, season, inks, inset, alignment),
                paint: (art, c, s) => frame(c, s, () {
                  art
                    ..paint(c, 'fondo/$print', inks)
                    ..paintSun(c, print, inks)
                    ..paintFront(c, print, season, inks);
                }),
              ),
      ),
    );
  }
}

class _SunPainter extends CustomPainter {
  final double Function() progress;
  final void Function(SumiArt, Canvas, Size, double) draw;
  final Object plate;
  _SunPainter(Listenable? tick, this.progress, this.draw, this.plate)
      : super(repaint: Listenable.merge([tick, SumiArt.ready]));

  @override
  void paint(Canvas canvas, Size size) {
    final art = SumiArt.ready.value;
    if (art != null) draw(art, canvas, size, progress());
  }

  @override
  bool shouldRepaint(_SunPainter old) => old.plate != plate;
}

/// Pictograma de una lista sobre su color.
class SumiPictogram extends StatelessWidget {
  final SumiArtwork artwork;
  final SumiPaper paper;
  final double radius;
  final double fill;

  const SumiPictogram({super.key, required this.artwork, required this.paper, this.radius = 14, this.fill = .78});

  @override
  Widget build(BuildContext context) {
    final inks = sumiInksFor(paper, artwork.earth);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(color: inks.field, borderRadius: BorderRadius.circular(radius)),
        child: SumiPlateLayer(
          plate: ('ficha', artwork.motif, inks, fill),
          paint: (art, canvas, size) {
            final side = size.shortestSide * fill;
            canvas
              ..save()
              ..translate((size.width - side) / 2, (size.height - side) / 2)
              ..scale(side / 120);
            art.paint(canvas, 'ficha/${artwork.motif.name}', inks);
            canvas.restore();
          },
        ),
      ),
    );
  }
}

enum SumiGlyph {
  inicio,
  suena,
  anadir,
  tiempo,
  play,
  pausa,
  sig,
  ant,
  atras,
  adelante,
  cerrar,
  mas,
  brocha,
  lupa,
  hecho,
  explorar,
  bandeja,
  ajustes,
  letra,
  cola,
  libro,
  indice,
  mezcla,
}

/// Icono tallado; sin [color] toma el del tema de iconos que lo rodea.
class SumiIcon extends StatelessWidget {
  final SumiGlyph glyph;
  final double size;
  final Color? color;
  const SumiIcon(this.glyph, {super.key, this.size = 24, this.color});

  @override
  Widget build(BuildContext context) => _Stamp(
        name: 'icono/${glyph.name}',
        box: 24,
        size: size,
        ink: color ?? IconTheme.of(context).color ?? sumiInk,
        cut: Colors.transparent,
        seal: Colors.transparent,
      );
}

class SumiSeal extends StatelessWidget {
  final double size;
  final Color color;
  final Color cut;
  const SumiSeal({super.key, this.size = 34, required this.color, this.cut = sumiCut});

  @override
  Widget build(BuildContext context) =>
      _Stamp(name: 'sello', box: 40, size: size, ink: color, cut: cut, seal: color);
}

class _Stamp extends StatelessWidget {
  final String name;
  final double box, size;
  final Color ink, cut, seal;
  const _Stamp({
    required this.name,
    required this.box,
    required this.size,
    required this.ink,
    required this.cut,
    required this.seal,
  });

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: Size.square(size),
          painter: _StampPainter(name, box, SumiInks(ink: ink, cut: cut, field: cut, sun: cut, seal: seal)),
        ),
      );
}

class _StampPainter extends CustomPainter {
  final String name;
  final double box;
  final SumiInks inks;
  _StampPainter(this.name, this.box, this.inks) : super(repaint: SumiArt.ready);

  @override
  void paint(Canvas canvas, Size size) {
    final art = SumiArt.ready.value;
    if (art == null) return;
    canvas.scale(size.shortestSide / box);
    art.paint(canvas, name, inks);
  }

  @override
  bool shouldRepaint(_StampPainter old) => old.name != name || old.inks != inks;
}

/// Letras de pie, una debajo de otra, como el nombre tallado en la lámina.
class SumiVertical extends StatelessWidget {
  final String text;
  final double size;

  /// Alto que puede ocupar: un nombre largo baja de cuerpo para caber.
  final double maxHeight;
  final Color color;
  const SumiVertical(this.text, {super.key, required this.size, required this.maxHeight, this.color = sumiInk});

  @override
  Widget build(BuildContext context) {
    final letters = text.trim().toUpperCase().characters.toList();
    final font = math.min(size, maxHeight / letters.length);
    final style = TextStyle(fontFamily: sumiDisplayFont, fontSize: font, height: 1, color: color);
    return Semantics(
      label: text,
      header: true,
      child: ExcludeSemantics(
        child: MediaQuery.withNoTextScaling(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final letter in letters)
              SizedBox(
                height: letter == ' ' ? font * .5 : font * .99,
                child: Text(letter, style: style),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Papel con grano: motas y fibras muy tenues, en una sola pasada por pantalla.
class SumiPaperBox extends StatelessWidget {
  final Color color;
  final Widget child;
  const SumiPaperBox({super.key, required this.color, required this.child});

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.passthrough, children: [
        Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: _GrainPainter(color), isComplex: true)),
        ),
        child,
      ]);
}

class _GrainPainter extends CustomPainter {
  final Color color;
  _GrainPainter(this.color) : super(repaint: _tile);

  static final ValueNotifier<ui.Image?> _tile = ValueNotifier(null);
  static bool _asked = false;

  static void _make() {
    if (_asked) return;
    _asked = true;
    final random = math.Random(5);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const n = 256.0;
    for (var i = 0; i < 2600; i++) {
      final tone = random.nextDouble() < .55 ? const Color(0xFF462D14) : const Color(0xFFFFF4DC);
      canvas.drawRect(
        Rect.fromLTWH(random.nextDouble() * n, random.nextDouble() * n, .6 + random.nextDouble() * 1.3,
            .6 + random.nextDouble()),
        Paint()..color = tone.withValues(alpha: .025 + random.nextDouble() * .07),
      );
    }
    for (var i = 0; i < 34; i++) {
      final x = random.nextDouble() * n, y = random.nextDouble() * n;
      final a = random.nextDouble() * 6.3, l = 5 + random.nextDouble() * 16;
      final tone = random.nextDouble() < .6 ? const Color(0xFF5A3C1C) : const Color(0xFFFFF8E4);
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(
              x + math.cos(a) * l * .6, y + math.sin(a) * l * .3, x + math.cos(a) * l, y + math.sin(a) * l),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .6
          ..color = tone.withValues(alpha: .035 + random.nextDouble() * .05),
      );
    }
    final picture = recorder.endRecording();
    picture.toImage(256, 256).then((image) => _tile.value = image, onError: (Object _) {});
  }

  @override
  void paint(Canvas canvas, Size size) {
    _make();
    final area = Offset.zero & size;
    canvas.drawRect(area, Paint()..color = color);
    final tile = _tile.value;
    if (tile == null) return;
    canvas.drawRect(
      area,
      Paint()
        ..shader = ImageShader(tile, TileMode.repeated, TileMode.repeated, Matrix4.identity().storage),
    );
  }

  @override
  bool shouldRepaint(_GrainPainter old) => old.color != color;
}
