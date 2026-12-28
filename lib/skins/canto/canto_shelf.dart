import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import 'canto_logic.dart';
import 'canto_options.dart';
import 'canto_spine.dart';
import 'canto_strings.dart';
import 'canto_widgets.dart';

const _pullCurve = Cubic(.32, .72, 0, 1);

/// Un estante: los lomos en fila sobre su tabla. Tocar un lomo saca la funda;
/// tocar la funda la reproduce; tocar otra vez el lomo la guarda. Sólo se
/// construyen los lomos a la vista, aunque haya cientos.
class CantoShelfRow extends StatefulWidget {
  final List<SpineItem> items;
  final SpineMetrics metrics;
  final String shelfId;
  final String? playingId;
  final ValueChanged<SpineItem> onPlay;
  final ValueChanged<SpineItem>? onLongPress;
  final double gutter;

  const CantoShelfRow({
    super.key,
    required this.items,
    required this.metrics,
    required this.onPlay,
    this.shelfId = '',
    this.playingId,
    this.onLongPress,
    this.gutter = kCantoGutter,
  });

  static const boardHeight = 6.0;
  static double heightOf(SpineMetrics m) => m.shelfHeight + boardHeight;

  @override
  State<CantoShelfRow> createState() => CantoShelfRowState();
}

class CantoShelfRowState extends State<CantoShelfRow> with SingleTickerProviderStateMixin {
  static const _gap = 3.0;
  final scroll = ScrollController();
  late final _pull = AnimationController(vsync: this, duration: const Duration(milliseconds: 260), value: 1);
  String? _open, _closing;

  SpineMetrics get _m => widget.metrics;
  bool get _faceOut => _m.look.storage == CantoStorage.frente;

  @override
  void dispose() {
    _pull.dispose();
    scroll.dispose();
    super.dispose();
  }

  double _base(int i) => (_faceOut ? _m.shelfHeight : _m.width(widget.items[i])) + _gap;

  double _pulled(String id) {
    if (_faceOut) return 0;
    final t = _pullCurve.transform(_pull.value);
    if (id == _open) return _m.shelfHeight * t;
    if (id == _closing) return _m.shelfHeight * (1 - t);
    return 0;
  }

  double _offsetOf(int index) {
    var x = 0.0;
    for (var i = 0; i < index; i++) {
      x += _base(i);
    }
    return x;
  }

  void toggle(int index) {
    final id = widget.items[index].id;
    setState(() {
      _closing = _open;
      _open = _open == id ? null : id;
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _pull.value = 1;
    } else {
      _pull.forward(from: 0);
    }
    if (_open == null || !scroll.hasClients) return;
    // Que la funda quede entera a la vista.
    final start = widget.gutter + _offsetOf(index);
    final end = start + _base(index) + _m.shelfHeight;
    final view = scroll.position.viewportDimension;
    double? to;
    if (end > scroll.offset + view) to = math.min(start - widget.gutter, end - view + widget.gutter);
    if (start < scroll.offset) to = start - widget.gutter;
    if (to == null) return;
    to = math.max(0, to);
    if (MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && scroll.hasClients) scroll.jumpTo(math.min(to!, scroll.position.maxScrollExtent));
      });
    } else {
      scroll.animateTo(to, duration: const Duration(milliseconds: 320), curve: _pullCurve);
    }
  }

  void jumpToIndex(int index) {
    if (scroll.hasClients) scroll.jumpTo(_offsetOf(index).clamp(0.0, scroll.position.maxScrollExtent));
  }

  void step(int direction) {
    if (!scroll.hasClients) return;
    final p = scroll.position;
    final to = (p.pixels + direction * p.viewportDimension * .8).clamp(0.0, p.maxScrollExtent);
    MediaQuery.disableAnimationsOf(context)
        ? p.jumpTo(to)
        : p.animateTo(to, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final look = _m.look;
    final long = widget.items.length > 12;
    return SizedBox(
      height: CantoShelfRow.heightOf(_m),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: CantoShelfRow.boardHeight,
            child: ColoredBox(color: look.calm ? look.line : look.wall.board),
          ),
          Positioned.fill(
            bottom: CantoShelfRow.boardHeight,
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                scrollbars: false,
                dragDevices: PointerDeviceKind.values.toSet(),
              ),
              child: AnimatedBuilder(
                animation: _pull,
                builder: (context, _) => ListView.builder(
                  controller: scroll,
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: widget.gutter),
                  itemCount: widget.items.length,
                  itemExtentBuilder: (i, _) => i >= widget.items.length ? null : _base(i) + _pulled(widget.items[i].id),
                  itemBuilder: _item,
                ),
              ),
            ),
          ),
          if (long)
            Positioned(left: 0, right: 0, bottom: -12, height: 30, child: _Scrubber(controller: scroll, look: look)),
        ],
      ),
    );
  }

  Widget _item(BuildContext context, int i) {
    final s = widget.items[i];
    final playing = s.id == widget.playingId;
    final h = _faceOut ? _m.shelfHeight : _m.height(s);
    final w = _base(i) - _gap;
    final out = _pulled(s.id);
    final colors = spineColors(s, _m, playing: playing, shelfId: widget.shelfId);
    final label = s.artist.isEmpty ? s.title : '${s.title}, ${s.artist}';
    final play = CantoStrings.play.of(context);
    return Align(
      alignment: Alignment.bottomLeft,
      child: SizedBox(
        height: h,
        child: Row(
          children: [
            if (_faceOut)
              _sleeve(s, h, colors, label, play)
            else
              Tooltip(
                message: label,
                triggerMode: TooltipTriggerMode.manual,
                waitDuration: const Duration(milliseconds: 600),
                child: Semantics(
                  button: true,
                  selected: playing,
                  expanded: s.id == _open,
                  label: label,
                  customSemanticsActions: {CustomSemanticsAction(label: play): () => widget.onPlay(s)},
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => toggle(i),
                    onLongPress: widget.onLongPress == null ? null : () => widget.onLongPress!(s),
                    onSecondaryTap: widget.onLongPress == null ? null : () => widget.onLongPress!(s),
                    child: RepaintBoundary(
                      child: CantoSpine(key: ValueKey(s.id), item: s, metrics: _m, width: w, height: h, playing: playing, shelfId: widget.shelfId),
                    ),
                  ),
                ),
              ),
            if (out > 0)
              ClipRect(
                child: SizedBox(
                  width: out,
                  child: OverflowBox(
                    alignment: Alignment.centerRight,
                    minWidth: _m.shelfHeight,
                    maxWidth: _m.shelfHeight,
                    child: _sleeve(s, h, colors, label, play, width: _m.shelfHeight),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sleeve(SpineItem s, double h, SpineColors colors, String label, String play, {double? width}) => Tooltip(
        message: label,
        triggerMode: TooltipTriggerMode.manual,
        waitDuration: const Duration(milliseconds: 600),
        child: Semantics(
          button: true,
          label: '$play: $label',
          child: GestureDetector(
            onTap: () => widget.onPlay(s),
            onLongPress: widget.onLongPress == null ? null : () => widget.onLongPress!(s),
            onSecondaryTap: widget.onLongPress == null ? null : () => widget.onLongPress!(s),
            child: ClipRect(
              child: SizedBox(
                width: width ?? h,
                height: h,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: CantoCover.item(s, size: math.max(width ?? h, h), look: _m.look)),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: ColoredBox(
                        color: colors.base,
                        child: SizedBox.square(dimension: 48, child: Icon(Icons.play_arrow_rounded, color: colors.ink, size: 28)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// La tabla de un estante largo hace de regla: marca dónde estás y se arrastra
/// para saltar.
class _Scrubber extends StatelessWidget {
  final ScrollController controller;
  final CantoLook look;
  const _Scrubber({required this.controller, required this.look});

  void _go(double x, double width) {
    if (!controller.hasClients) return;
    final p = controller.position;
    final part = p.viewportDimension / (p.maxScrollExtent + p.viewportDimension);
    p.jumpTo((((x / width) - part / 2) / (1 - part) * p.maxScrollExtent).clamp(0.0, p.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => Semantics(
          label: CantoStrings.jumpAlong.of(context),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (d) => _go(d.localPosition.dx, box.maxWidth),
            onHorizontalDragUpdate: (d) => _go(d.localPosition.dx, box.maxWidth),
            child: RepaintBoundary(child: CustomPaint(painter: _ThumbPainter(controller, look.calm ? look.bar : look.ink))),
          ),
        ),
      );
}

class _ThumbPainter extends CustomPainter {
  final ScrollController controller;
  final Color color;
  _ThumbPainter(this.controller, this.color) : super(repaint: controller);

  @override
  void paint(Canvas canvas, Size size) {
    if (!controller.hasClients || !controller.position.hasContentDimensions) return;
    final p = controller.position;
    if (p.maxScrollExtent <= 0) return;
    final width = math.max(28.0, size.width * p.viewportDimension / (p.maxScrollExtent + p.viewportDimension));
    final x = (size.width - width) * (p.pixels / p.maxScrollExtent).clamp(0.0, 1.0);
    canvas.drawRect(Rect.fromLTWH(x, 12, width, CantoShelfRow.boardHeight), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ThumbPainter old) => old.color != color || old.controller != controller;
}

/// Un estante con los discos tumbados: los primeros, y el resto dentro.
class CantoPileRow extends StatelessWidget {
  static const shown = 6;
  static const _each = 32.0;

  final List<SpineItem> items;
  final SpineMetrics metrics;
  final String shelfId;
  final String? playingId;
  final ValueChanged<SpineItem> onPlay;
  final ValueChanged<SpineItem>? onLongPress;
  const CantoPileRow({super.key, required this.items, required this.metrics, required this.onPlay, this.shelfId = '', this.playingId, this.onLongPress});

  static const height = shown * _each + 6 + CantoShelfRow.boardHeight;

  @override
  Widget build(BuildContext context) {
    final look = metrics.look;
    // La que suena no se queda escondida al fondo de la pila.
    final at = items.indexWhere((s) => s.id == playingId);
    final from = at < shown ? 0 : at - shown + 1;
    final pile = items.skip(from).take(shown).toList();
    return SizedBox(
      height: height,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (final s in pile)
            Padding(
              padding: EdgeInsets.fromLTRB(kCantoGutter + stableHash(s.id) % 5 * 4, 0, kCantoGutter + stableHash('${s.id}-') % 7 * 9, 1),
              child: Semantics(
                button: true,
                label: '${CantoStrings.play.of(context)}: ${s.title}, ${s.artist}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onPlay(s),
                  onLongPress: onLongPress == null ? null : () => onLongPress!(s),
                  onSecondaryTap: onLongPress == null ? null : () => onLongPress!(s),
                  child: ExcludeSemantics(
                    child: CantoLyingSpine(item: s, metrics: metrics, height: _each - 1, playing: s.id == playingId, shelfId: shelfId),
                  ),
                ),
              ),
            ),
          Container(height: CantoShelfRow.boardHeight, color: look.calm ? look.line : look.wall.board),
        ],
      ),
    );
  }
}
