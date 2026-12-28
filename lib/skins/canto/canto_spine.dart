import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/cover_color.dart';
import 'canto_lettering.dart';
import 'canto_logic.dart';
import 'canto_options.dart';
import 'canto_widgets.dart';

/// Colores sacados de las carátulas, de una en una y sólo de los lomos que se
/// ven: leerlas todas a la vez trabaría el desplazamiento.
abstract final class CantoCoverTones {
  static final Map<String, Color?> _known = {};
  static final Queue<(String, VoidCallback)> _waiting = Queue();
  static bool _busy = false;

  static Color? of(String artPath) => _known[artPath];

  static void request(String artPath, VoidCallback ready) {
    if (artPath.isEmpty || _known.containsKey(artPath)) return;
    _waiting.addLast((artPath, ready));
    if (_waiting.length > 60) _waiting.removeFirst();
    _drain();
  }

  static Future<void> _drain() async {
    if (_busy) return;
    _busy = true;
    while (_waiting.isNotEmpty) {
      final (path, ready) = _waiting.removeLast();
      if (!_known.containsKey(path)) {
        if (_known.length > 2000) _known.clear();
        _known[path] = await coverAccentColor(path);
      }
      ready();
    }
    _busy = false;
  }
}

typedef SpineColors = ({Color base, Color ink, Color band});

const _series = [(0xFF1437D1, 0xFFFFFFFF), (0xFFC8D3DA, 0xFF0E1318), (0xFFFF5B26, 0xFF1C0A04), (0xFF0E1318, 0xFFF2F4F2), (0xFFF2C12E, 0xFF17140D)];
const _heat = [(0xFFF7F4EA, 0xFF1C1712), (0xFFF4D5A2, 0xFF1C1712), (0xFFF09A55, 0xFF1C0A04), (0xFFD9431F, 0xFF160402), (0xFF7A1220, 0xFFFFF0E4)];

SpineColors spineColors(SpineItem s, SpineMetrics m, {required bool playing, String shelfId = ''}) {
  final look = m.look;
  if (playing) return (base: look.pop, ink: look.onPop, band: look.onPop);
  final h = stableHash(s.id);
  switch (look.colorBy) {
    case CantoColorBy.suave:
      final (c, t) = look.softTones[const [1, 0, 2, 1, 3, 0, 2][h % 7]];
      return (base: c, ink: t, band: look.softTones[(h + 1) % 4].$1);
    case CantoColorBy.funda:
      final cover = CantoCoverTones.of(s.artPath);
      if (cover == null) break;
      const cream = Color(0xFFFBF8F1);
      final band = HSLColor.fromColor(cover);
      final accent = band.withHue((band.hue + 40) % 360).withLightness(.62).withSaturation(math.max(.45, band.saturation)).toColor();
      return h % 3 == 0 && contrast(cover, cream) >= 4.5
          ? (base: cream, ink: cover, band: cover)
          : (base: cover, ink: contrast(cream, cover) >= 4.5 ? cream : const Color(0xFF111111), band: accent);
    case CantoColorBy.estante:
      final (c, t) = _series[stableHash(shelfId) % _series.length];
      return (base: Color(c), ink: Color(t), band: Color(_series[(stableHash(shelfId) + 2) % _series.length].$1));
    case CantoColorBy.escuchas:
      final (c, t) = _heat[(m.levelOfPlays(s) * 4.99).floor().clamp(0, 4)];
      return (base: Color(c), ink: Color(t), band: Color(t));
  }
  final (c, t) = _series[h % _series.length];
  return (base: Color(c), ink: Color(t), band: Color(_series[(h ~/ 7 + 1) % _series.length].$1));
}

/// Un lomo de pie. Sin gestos: los pone quien lo coloca.
class CantoSpine extends StatefulWidget {
  final SpineItem item;
  final SpineMetrics metrics;
  final double width, height;
  final bool playing;
  final String shelfId;
  const CantoSpine({super.key, required this.item, required this.metrics, required this.width, required this.height, this.playing = false, this.shelfId = ''});

  @override
  State<CantoSpine> createState() => _CantoSpineState();
}

mixin _CoverTone<T extends StatefulWidget> on State<T> {
  void requestTone(CantoLook look, SpineItem s) {
    if (look.colorBy == CantoColorBy.funda) {
      CantoCoverTones.request(s.artPath, () {
        if (mounted) setState(() {});
      });
    }
  }
}

class _CantoSpineState extends State<CantoSpine> with _CoverTone {
  @override
  Widget build(BuildContext context) {
    final look = widget.metrics.look;
    final s = widget.item;
    requestTone(look, s);
    final colors = spineColors(s, widget.metrics, playing: widget.playing, shelfId: widget.shelfId);
    final w = widget.width, h = widget.height;
    final down = look.reading == CantoReading.baja;
    final title = s.spineTitle;
    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(
        child: Container(
          width: w,
          height: h,
          color: colors.base,
          child: look.calm ? _calm(look, title, colors, down) : _dense(look, title, colors, down),
        ),
      ),
    );
  }

  Widget _turned(CantoLook look, String title, Color ink, bool down, double length, double thickness, double max) {
    final fit = CantoLettering.fit(title, look, length: length, thickness: thickness, max: max);
    return RotatedBox(
      quarterTurns: down ? 1 : 3,
      child: SizedBox(
        width: length,
        height: thickness,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(title, maxLines: fit.lines, overflow: TextOverflow.ellipsis, softWrap: fit.lines > 1, style: CantoLettering.style(look, fit, ink)),
        ),
      ),
    );
  }

  Widget _calm(CantoLook look, String title, SpineColors c, bool down) {
    final length = widget.height - 28;
    return Center(child: _turned(look, title, c.ink, down, length, widget.width, 19 * (widget.metrics.scale > 1 ? 1.08 : 1)));
  }

  Widget _dense(CantoLook look, String title, SpineColors c, bool down) {
    final s = widget.item;
    final w = widget.width;
    final kind = stableHash('${s.id}·') % 6;
    final art = kind == 1 && s.artPath.isNotEmpty;
    final top = switch (kind) { 0 => 20.0, 2 => 24.0, 5 => 10.0, _ => 0.0 };
    final bottom = art ? 34.0 : switch (kind) { 0 => 10.0, 3 => 22.0, 5 => 10.0, _ => 0.0 };
    final roomy = w >= 40;
    final foot = roomy ? 22.0 : 6.0;
    final length = widget.height - top - bottom - foot - 10;
    final side = roomy && s.artist.isNotEmpty ? 14.0 : 0.0;
    return Column(
      children: [
        if (top > 0) SizedBox(height: top, width: w, child: CustomPaint(painter: _BandPainter(kind == 2 ? 1 : 0, c.band, c.base))),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          textDirection: TextDirection.ltr,
          children: [
            if (side > 0)
              RotatedBox(
                quarterTurns: down ? 1 : 3,
                child: SizedBox(
                  width: length,
                  height: side,
                  child: Text(s.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.ink, fontSize: 9.5, height: 1.2, fontWeight: FontWeight.w500)),
                ),
              ),
            _turned(look, title, c.ink, down, length, w - side - 4, math.min(34, w * .52)),
          ],
        ),
        const Spacer(),
        if (roomy)
          SizedBox(
            height: 18,
            child: Text(cantoClock(s.seconds), style: TextStyle(color: c.ink, fontSize: 10.5, fontWeight: FontWeight.w700)),
          ),
        if (bottom > 0)
          SizedBox(
            height: bottom,
            width: w,
            child: art
                ? Image.file(File(s.artPath), fit: BoxFit.cover, cacheHeight: 160, errorBuilder: (_, _, _) => ColoredBox(color: c.band))
                : CustomPaint(painter: _BandPainter(kind == 3 ? 2 : 0, c.band, c.base)),
          ),
      ],
    );
  }
}

/// Remate del lomo: liso, a rayas o de puntos.
class _BandPainter extends CustomPainter {
  final int kind;
  final Color color, base;
  _BandPainter(this.kind, this.color, this.base);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    switch (kind) {
      case 1:
        for (var y = 0.0; y < size.height; y += 8) {
          canvas.drawRect(Rect.fromLTWH(0, y, size.width, 4), p);
        }
      case 2:
        for (var y = 5.0; y < size.height; y += 10) {
          for (var x = 6.0; x < size.width; x += 10) {
            canvas.drawCircle(Offset(x, y), 3, p);
          }
        }
      default:
        canvas.drawRect(Offset.zero & size, p);
    }
  }

  @override
  bool shouldRepaint(_BandPainter old) => old.color != color || old.kind != kind;
}

/// Un lomo tumbado: pilas, listas y búsquedas.
class CantoLyingSpine extends StatefulWidget {
  final SpineItem item;
  final SpineMetrics metrics;
  final bool playing;
  final String shelfId;
  final double height;
  final Widget? trailing;
  final bool showArtist;
  const CantoLyingSpine({
    super.key,
    required this.item,
    required this.metrics,
    this.playing = false,
    this.shelfId = '',
    this.height = 52,
    this.trailing,
    this.showArtist = true,
  });

  @override
  State<CantoLyingSpine> createState() => _CantoLyingSpineState();
}

class _CantoLyingSpineState extends State<CantoLyingSpine> with _CoverTone {
  @override
  Widget build(BuildContext context) {
    final look = widget.metrics.look;
    final s = widget.item;
    requestTone(look, s);
    final c = spineColors(s, widget.metrics, playing: widget.playing, shelfId: widget.shelfId);
    final missing = s.song?.missing ?? false;
    return Container(
      height: widget.height,
      color: c.base,
      child: Row(
        children: [
          if (!look.calm) Container(width: 12 + (stableHash(s.id) % 3) * 6.0, color: c.band),
          const SizedBox(width: 14),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final artist = widget.showArtist && s.artist.isNotEmpty;
                final share = artist ? math.min(130.0, box.maxWidth * .34) : 0.0;
                final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.25);
                final fit = CantoLettering.fit(s.spineTitle, look,
                    length: box.maxWidth - share - 10, thickness: math.min(widget.height, 38), max: (look.calm ? 18 : math.min(22, widget.height * .62)) * scale);
                return MediaQuery.withNoTextScaling(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.spineTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CantoLettering.style(look, SpineFit(math.max(13, fit.size), fit.width, 1), c.ink)
                              .copyWith(decoration: missing ? TextDecoration.lineThrough : null, decorationColor: c.ink),
                        ),
                      ),
                      if (artist) ...[
                        const SizedBox(width: 10),
                        SizedBox(
                          width: share,
                          child: Text(s.artist,
                              maxLines: 1, textAlign: TextAlign.right, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.ink, fontSize: 12.5 * scale)),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          if (widget.trailing != null)
            IconTheme.merge(data: IconThemeData(color: c.ink), child: widget.trailing!)
          else
            const SizedBox(width: 14),
        ],
      ),
    );
  }
}
