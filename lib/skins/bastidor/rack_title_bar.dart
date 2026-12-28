import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../../services/desktop_title_bar.dart';
import '../skin_strings.dart';
import 'bastidor_strings.dart';
import 'rack_look.dart';

/// El canto superior del bastidor: marca, zona de arrastre y los tres botones.
class RackTitleBar extends StatefulWidget {
  const RackTitleBar({super.key});

  @override
  State<RackTitleBar> createState() => _RackTitleBarState();
}

class _RackTitleBarState extends State<RackTitleBar> with WindowListener {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _read();
  }

  Future<void> _read() async {
    final value = await windowManager.isMaximized();
    if (mounted && value != _maximized) setState(() => _maximized = value);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() => setState(() => _maximized = true);

  @override
  void onWindowUnmaximize() => setState(() => _maximized = false);

  void _run(WindowCaptionAction action) => switch (action) {
        WindowCaptionAction.minimize => windowManager.minimize(),
        WindowCaptionAction.maximize => windowManager.maximize(),
        WindowCaptionAction.restore => windowManager.unmaximize(),
        WindowCaptionAction.close => windowManager.close(),
      };

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final spec = desktopTitleBarFor(maximized: _maximized);
    final bar = Material(
      color: p.wall,
      child: SizedBox(
        height: spec.height,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (_) => windowManager.startDragging(),
              onDoubleTap: () => _run(titleBarDoubleClickAction(maximized: _maximized)),
              child: Padding(
                padding: const EdgeInsets.only(left: 14, top: 6),
                child: Row(children: [
                  Image.asset('assets/icon/app_icon.png', width: 18, height: 18),
                  const SizedBox(width: 10),
                  Text('Heardy', style: RackType.row(wallInk(p), size: 16)),
                ]),
              ),
            ),
          ),
          for (final action in spec.buttons)
            _Caption(action: action, ink: wallInk(p), onPressed: () => _run(action)),
        ]),
      ),
    );
    if (spec.resizeEdge == 0) return bar;
    // Con altura acotada: `DragToResizeArea` lleva por dentro una `Column` con
    // `Expanded`.
    return SizedBox(
      height: spec.height,
      child: DragToResizeArea(
        resizeEdgeSize: spec.resizeEdge,
        enableResizeEdges: const [ResizeEdge.topLeft, ResizeEdge.top, ResizeEdge.topRight],
        child: bar,
      ),
    );
  }
}

/// La tinta que mejor se lee sobre la pared del bastidor.
Color wallInk(RackPaint p) {
  double contrast(Color a, Color b) {
    final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
    return x > y ? x / y : y / x;
  }

  return [p.ink, p.key, p.wellInk].reduce((a, b) => contrast(b, p.wall) > contrast(a, p.wall) ? b : a);
}

class _Caption extends StatefulWidget {
  final WindowCaptionAction action;
  final Color ink;
  final VoidCallback onPressed;
  const _Caption({required this.action, required this.ink, required this.onPressed});

  @override
  State<_Caption> createState() => _CaptionState();
}

class _CaptionState extends State<_Caption> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final close = widget.action == WindowCaptionAction.close;
    final SkinText name = switch (widget.action) {
      WindowCaptionAction.minimize => BastidorStrings.minimize,
      WindowCaptionAction.maximize => BastidorStrings.maximize,
      WindowCaptionAction.restore => BastidorStrings.restore,
      WindowCaptionAction.close => BastidorStrings.close,
    };
    return Semantics(
      button: true,
      label: name.of(context),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          child: ColoredBox(
            color: !_hover
                ? Colors.transparent
                : close
                    ? const Color(0xFFC42B1C)
                    : widget.ink.withValues(alpha: .14),
            child: SizedBox(
              width: windowCaptionButtonWidth,
              child: Center(
                child: CustomPaint(
                  size: const Size.square(10),
                  painter: _Glyph(widget.action, _hover && close ? Colors.white : widget.ink),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Glyph extends CustomPainter {
  final WindowCaptionAction action;
  final Color color;
  const _Glyph(this.action, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final w = size.width;
    switch (action) {
      case WindowCaptionAction.minimize:
        canvas.drawLine(Offset(0, w / 2), Offset(w, w / 2), paint);
      case WindowCaptionAction.maximize:
        canvas.drawRect(Rect.fromLTWH(.5, .5, w - 1, w - 1), paint);
      case WindowCaptionAction.restore:
        canvas.drawRect(Rect.fromLTWH(.5, 2.5, w - 3, w - 3), paint);
        canvas.drawPath(
            Path()
              ..moveTo(2.5, 2.5)
              ..lineTo(2.5, .5)
              ..lineTo(w - .5, .5)
              ..lineTo(w - .5, w - 2.5)
              ..lineTo(w - 2.5, w - 2.5),
            paint);
      case WindowCaptionAction.close:
        canvas.drawLine(Offset.zero, Offset(w, w), paint);
        canvas.drawLine(Offset(w, 0), Offset(0, w), paint);
    }
  }

  @override
  bool shouldRepaint(_Glyph old) => old.action != action || old.color != color;
}
