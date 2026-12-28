import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../../services/desktop_title_bar.dart';
import '../../theme/app_colors.dart';
import 'noir_style.dart';
import 'noir_wordmark.dart';

/// Barra de título de Noir: el nombre a la izquierda y los tres botones de
/// Windows a la derecha. El comportamiento es el de `DesktopTitleBar`.
class NoirTitleBar extends StatefulWidget {
  const NoirTitleBar({super.key});

  @override
  State<NoirTitleBar> createState() => _NoirTitleBarState();
}

class _NoirTitleBarState extends State<NoirTitleBar> with WindowListener {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.isMaximized().then((value) {
      if (mounted && value != _maximized) setState(() => _maximized = value);
    });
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
    final spec = desktopTitleBarFor(maximized: _maximized);
    final bar = Material(
      color: const Color(0xFF070405),
      child: SizedBox(
        height: spec.height,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (_) => windowManager.startDragging(),
              onDoubleTap: () => _run(titleBarDoubleClickAction(maximized: _maximized)),
              child: const Padding(
                padding: EdgeInsets.only(left: 22),
                child: Align(alignment: Alignment.centerLeft, child: NoirWordmark(size: 15)),
              ),
            ),
          ),
          for (final action in spec.buttons) _Caption(action: action, onPressed: () => _run(action)),
        ]),
      ),
    );
    if (spec.resizeEdge == 0) return bar;
    // `DragToResizeArea` necesita una altura acotada.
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

class _Caption extends StatefulWidget {
  final WindowCaptionAction action;
  final VoidCallback onPressed;
  const _Caption({required this.action, required this.onPressed});

  @override
  State<_Caption> createState() => _CaptionState();
}

class _CaptionState extends State<_Caption> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            width: windowCaptionButtonWidth,
            color: !_hover
                ? Colors.transparent
                : widget.action == WindowCaptionAction.close
                    ? const Color(0xFFC42B1C)
                    : AppColors.ink(.1),
            alignment: Alignment.center,
            child: CustomPaint(
              size: const Size.square(10),
              painter: _CaptionPainter(widget.action, _hover ? Colors.white : NoirColors.soft),
            ),
          ),
        ),
      );
}

class _CaptionPainter extends CustomPainter {
  final WindowCaptionAction action;
  final Color color;
  const _CaptionPainter(this.action, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final w = size.width, h = size.height;
    switch (action) {
      case WindowCaptionAction.minimize:
        canvas.drawLine(Offset(0, h / 2), Offset(w, h / 2), p);
      case WindowCaptionAction.maximize:
        canvas.drawRect(Rect.fromLTWH(.5, .5, w - 1, h - 1), p);
      case WindowCaptionAction.restore:
        canvas.drawRect(Rect.fromLTWH(.5, 2.5, w - 3, h - 3), p);
        canvas.drawPath(
            Path()
              ..moveTo(2.5, 2.5)
              ..lineTo(2.5, .5)
              ..lineTo(w - .5, .5)
              ..lineTo(w - .5, h - 2.5)
              ..lineTo(w - 2.5, h - 2.5),
            p);
      case WindowCaptionAction.close:
        canvas.drawLine(Offset.zero, Offset(w, h), p);
        canvas.drawLine(Offset(w, 0), Offset(0, h), p);
    }
  }

  @override
  bool shouldRepaint(_CaptionPainter old) => old.action != action || old.color != color;
}
