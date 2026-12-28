import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../providers/skin_provider.dart';
import '../theme/app_theme.dart';
import 'skin.dart';
import 'skin_palette.dart';

/// Telón del cambio de tema: el fondo del tema nuevo crece desde donde se tocó,
/// la interfaz cambia cuando ya no se ve nada de la anterior, y el telón se
/// desvanece. Con las animaciones del sistema desactivadas es un fundido corto.
class SkinTransition extends StatefulWidget {
  final Widget child;
  const SkinTransition({super.key, required this.child});

  static const cover = Duration(milliseconds: 420);

  /// Cubre también la animación de `ThemeData` (200 ms) y el primer cuadro del
  /// tema nuevo, que es el más pesado.
  static const hold = Duration(milliseconds: 300);
  static const uncover = Duration(milliseconds: 340);
  static const _still = Duration(milliseconds: 140);

  /// Cambia al tema [skin] con el telón. Donde no hay telón (una pantalla
  /// montada suelta) cambia en el acto.
  static Future<void> apply(BuildContext context, SkinProvider skins, HeardySkin skin) async {
    if (skin.id == skins.id) return;
    final host = context.findAncestorStateOfType<_SkinTransitionState>();
    if (host == null) return skins.apply(skin.id);
    final box = context.findRenderObject();
    final origin = box is RenderBox && box.hasSize ? box.localToGlobal(box.size.center(Offset.zero)) : null;
    await host._run(skins, skin, origin);
  }

  @override
  State<SkinTransition> createState() => _SkinTransitionState();
}

typedef _Curtain = ({List<Color> background, Color ink, String name, String? font, Offset? origin});

class _SkinTransitionState extends State<SkinTransition> with TickerProviderStateMixin {
  late final AnimationController _cover;
  late final AnimationController _uncover;
  _Curtain? _curtain;

  @override
  void initState() {
    super.initState();
    _cover = AnimationController(vsync: this);
    _uncover = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _cover.dispose();
    _uncover.dispose();
    super.dispose();
  }

  Future<void> _run(SkinProvider skins, HeardySkin skin, Offset? origin) async {
    if (_curtain != null) return;
    final still = MediaQuery.disableAnimationsOf(context);
    final options = skins.optionsOf(skin.id);
    final SkinPalette? palette = skin.palette(options);
    final type = skin.typography(options);
    final own = context.findRenderObject();
    setState(() {
      _curtain = (
        background: palette == null
            ? AppTheme.originalBackground
            : [palette.backgroundTop, palette.backgroundMid, palette.backgroundBottom],
        ink: palette?.onSurface ?? Colors.white,
        name: skin.name.of(context),
        font: type.display ?? type.body,
        origin: still || origin == null || own is! RenderBox ? null : own.globalToLocal(origin),
      );
    });
    _cover.duration = still ? SkinTransition._still : SkinTransition.cover;
    _uncover.duration = still ? SkinTransition._still : SkinTransition.uncover;
    _uncover.value = 0;
    try {
      await _cover.forward(from: 0).orCancel;
      unawaited(skins.apply(skin.id));
      await SchedulerBinding.instance.endOfFrame;
      await Future<void>.delayed(SkinTransition.hold);
      if (mounted) await _uncover.forward(from: 0).orCancel;
    } on TickerCanceled {
      // La app se cerró a mitad del cambio.
    } finally {
      if (mounted) setState(() => _curtain = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final curtain = _curtain;
    return Stack(
      fit: StackFit.expand,
      textDirection: TextDirection.ltr,
      children: [
        widget.child,
        if (curtain != null)
          Positioned.fill(
            // Opaco al toque: a mitad del cambio no se pulsa nada de debajo.
            child: AbsorbPointer(
              child: ExcludeSemantics(
                child: FadeTransition(
                  key: const Key('skin_transition'),
                  opacity: ReverseAnimation(CurvedAnimation(parent: _uncover, curve: Curves.easeOut)),
                  child: CustomPaint(
                    painter: _CurtainPainter(_cover, curtain),
                    child: Center(
                      child: FadeTransition(
                        opacity: CurvedAnimation(parent: _cover, curve: const Interval(0.45, 1, curve: Curves.easeOut)),
                        child: Text(
                          curtain.name,
                          style: TextStyle(
                            color: curtain.ink,
                            fontFamily: curtain.font,
                            fontSize: 34,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CurtainPainter extends CustomPainter {
  final Animation<double> progress;
  final _Curtain curtain;
  _CurtainPainter(this.progress, this.curtain) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: curtain.background,
      ).createShader(rect);
    final origin = curtain.origin;
    if (progress.value >= 1) {
      canvas.drawRect(rect, paint);
    } else if (origin == null) {
      canvas.saveLayer(rect, Paint()..color = Color.fromRGBO(0, 0, 0, progress.value));
      canvas.drawRect(rect, paint);
      canvas.restore();
    } else {
      final reach = [rect.topLeft, rect.topRight, rect.bottomLeft, rect.bottomRight]
          .map((corner) => (corner - origin).distance)
          .reduce(math.max);
      canvas.clipRect(rect);
      canvas.drawCircle(origin, reach * Curves.easeInOutCubic.transform(progress.value), paint);
    }
  }

  @override
  bool shouldRepaint(_CurtainPainter old) => old.curtain != curtain;
}
