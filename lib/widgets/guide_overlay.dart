import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/guide.dart';
import '../providers/guide_controller.dart';
import '../services/desktop_layout.dart';
import '../services/guide_logic.dart';
import '../theme/app_theme.dart';
import '../theme/app_colors.dart';

/// Capa de las guías. Va por encima del `Navigator` (en `MaterialApp.builder`),
/// así un mismo hueco sirve para la ruta raíz y para el navegador anidado del
/// escritorio.
class GuideOverlay extends StatelessWidget {
  final Widget child;

  const GuideOverlay({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final guide = context.watch<GuideController>();
    return Stack(
      fit: StackFit.passthrough,
      children: [
        // El orden y el tipo no cambian al empezar o acabar una guía: el
        // `Navigator` de debajo conserva su estado.
        ExcludeFocus(
          excluding: guide.active && !guide.suspended && !guide.step!.interactive,
          child: ExcludeSemantics(
            excluding: guide.active && !guide.suspended && !guide.step!.interactive,
            child: child,
          ),
        ),
        if (guide.active) const Positioned.fill(child: _GuideLayer()),
      ],
    );
  }
}

class _GuideLayer extends StatefulWidget {
  const _GuideLayer();

  @override
  State<_GuideLayer> createState() => _GuideLayerState();
}

class _GuideLayerState extends State<_GuideLayer> {
  static const _patience = Duration(seconds: 1);

  late final GuideController _guide;
  final _focus = FocusNode(debugLabel: 'guide');
  Timer? _patienceTimer;
  int _token = -1;
  bool _watching = false;
  bool _gaveUp = false;
  bool _revealed = false;
  bool _seeking = false;
  bool _wasSuspended = false;
  Rect? _hole;

  @override
  void initState() {
    super.initState();
    _guide = context.read<GuideController>()..addListener(_onGuide);
    _onGuide();
    _watch();
  }

  @override
  void dispose() {
    _guide.removeListener(_onGuide);
    _patienceTimer?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _onGuide() {
    if (!_guide.active || _token == _guide.stepToken) return;
    _token = _guide.stepToken;
    _gaveUp = false;
    _revealed = false;
    _seeking = false;
    _hole = null;
    _patienceTimer?.cancel();
    _patienceTimer = Timer(_patience, () {
      if (mounted) setState(() => _gaveUp = true);
    });
    _focusCard();
    if (mounted) setState(() {});
  }

  void _focusCard() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });

  /// Observa cada fotograma que la app dibuje, sin pedir ninguno: no hay ticker
  /// que mantenga la pantalla despierta mientras el usuario lee.
  void _watch() {
    if (_watching) return;
    _watching = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _watching = false;
      if (!mounted || !_guide.active) return;
      _observe();
      _watch();
    });
  }

  void _observe() {
    final token = _guide.stepToken;
    _guide.observe();
    if (!_guide.active || _guide.stepToken != token) return;

    Rect? hole;
    if (!_guide.suspended && _guide.requirementMet) {
      final anchor = _guide.anchorOf(_guide.step!.target);
      if (anchor == null) {
        _seek();
      } else {
        if (!_revealed) {
          _revealed = true;
          _seeking = false;
          Scrollable.ensureVisible(anchor.anchorContext, alignment: 0.15);
        }
        hole = _rectOf(anchor);
        // Algo de más arriba terminó de cargar y lo empujó fuera de la vista.
        if (hole == null) _revealed = false;
      }
    }
    if (hole != _hole) setState(() => _hole = hole);

    // Un diálogo se quedó con el foco: al cerrarse, el teclado vuelve a la guía.
    if (_wasSuspended && !_guide.suspended) _focusCard();
    _wasSuspended = _guide.suspended;
  }

  Rect? _rectOf(GuideAnchor anchor) {
    final host = context.findRenderObject() as RenderBox?;
    final box = anchor.anchorContext.findRenderObject() as RenderBox?;
    if (host == null || box == null) return null;
    final origin = box.localToGlobal(Offset.zero) - host.localToGlobal(Offset.zero);
    final rect = (origin & box.size).inflate(6).intersect(Offset.zero & host.size);
    return rect.isEmpty ? null : rect;
  }

  /// Recorre la lista a saltos de casi una pantalla hasta que el objetivo se
  /// construya: `ListView` no crea lo que queda lejos de la vista.
  void _seek() {
    final area = _guide.step!.area;
    final anchor = area == null ? null : _guide.anchorOf(area);
    if (anchor == null) return;
    final position = _findScrollable(anchor.anchorContext)?.position;
    if (position == null || !position.hasContentDimensions) return;
    if (!_seeking) {
      _seeking = true;
      position.jumpTo(0);
    } else if (position.pixels < position.maxScrollExtent) {
      position.jumpTo((position.pixels + position.viewportDimension * 0.8).clamp(0, position.maxScrollExtent));
    } else {
      return;
    }
    WidgetsBinding.instance.scheduleFrame();
  }

  ScrollableState? _findScrollable(BuildContext root) {
    ScrollableState? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement && element.state is ScrollableState) {
        found = element.state as ScrollableState;
        return;
      }
      element.visitChildElements(visit);
    }

    root.visitChildElements(visit);
    return found;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      _guide.close();
    } else if (key == LogicalKeyboardKey.arrowRight) {
      _guide.next();
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _guide.back();
    } else if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      // Se resuelve aquí: en Windows, espacio controla la reproducción antes
      // de llegar a los atajos por defecto que activan un botón.
      final focused = FocusManager.instance.primaryFocus?.context;
      if (node.hasPrimaryFocus || focused == null) {
        _guide.next();
      } else {
        Actions.maybeInvoke(focused, const ActivateIntent());
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    // `watch`: el texto cambia con el paso.
    final guide = context.watch<GuideController>();
    if (!guide.active || guide.suspended) return const SizedBox.shrink();
    final step = guide.step!;
    final media = MediaQuery.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final showCard = _hole != null || _gaveUp || !guide.requirementMet;

    return LayoutBuilder(
      builder: (context, constraints) {
        final insets = media.padding;
        final bottom = media.viewInsets.bottom > insets.bottom ? media.viewInsets.bottom : insets.bottom;
        final usable = Rect.fromLTRB(
          insets.left + 12,
          insets.top + 12,
          constraints.maxWidth - insets.right - 12,
          (constraints.maxHeight - bottom - 12).clamp(insets.top + 40, double.infinity),
        );
        final place = placeGuideCard(usable, _hole);
        return Stack(
          children: [
            Positioned.fill(
              child: _AnimatedScrim(
                hole: _hole,
                passThrough: step.interactive,
                duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
              ),
            ),
            if (showCard)
              Positioned.fromRect(
                rect: place.region,
                child: Align(
                  alignment: _alignment(place.side, place.region, step.keepClear),
                  child: Focus(
                    focusNode: _focus,
                    onKeyEvent: _onKey,
                    child: _GuideCard(key: ValueKey(guide.stepToken), guide: guide),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Pegada al hueco, y sobre su eje, para que se lea a quién señala.
  Alignment _alignment(GuideCardSide side, Rect region, bool keepClear) {
    final hole = _hole;
    double axis(double center, double start, double size) =>
        size <= 0 ? 0 : (((center - start) / size) * 2 - 1).clamp(-1.0, 1.0);
    final x = hole == null ? 0.0 : axis(hole.center.dx, region.left, region.width);
    final y = hole == null ? 0.0 : axis(hole.center.dy, region.top, region.height);
    return switch (side) {
      GuideCardSide.below => Alignment(x, keepClear ? 1 : -1),
      GuideCardSide.above => Alignment(x, keepClear ? -1 : 1),
      GuideCardSide.right => Alignment(-1, y),
      GuideCardSide.left => Alignment(1, y),
      GuideCardSide.over => Alignment.bottomCenter,
      GuideCardSide.center => Alignment.center,
    };
  }
}

class _GuideCard extends StatelessWidget {
  final GuideController guide;

  const _GuideCard({super.key, required this.guide});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final step = guide.step!;
    final desktop = isDesktopLayout(MediaQuery.sizeOf(context).width);
    final progress = guide.progress;
    final needsFolder = !guide.requirementMet && step.requires == GuideRequirement.folder;
    final text = guide.requirementMet
        ? step.copy(l10n, desktop: desktop)
        : needsFolder
            ? l10n.guideNeedsFolder
            : l10n.guideNeedsTwoSongs;
    final last = progress.position == progress.total;

    final message = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          container: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.guideProgress(guide.title(l10n), progress.position, progress.total),
                style: TextStyle(
                  color: AppColors.ink(0.65),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(text, style: TextStyle(color: AppColors.onSurface, fontSize: 15, height: 1.45)),
            ],
          ),
        ),
        if (needsFolder) ...[
          const SizedBox(height: 14),
          FilledButton(
            key: const Key('guide_choose_folder'),
            onPressed: guide.goToFolderStep,
            child: Text(l10n.guideChooseFolderFirst, textAlign: TextAlign.center),
          ),
        ],
      ],
    );
    final buttons = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (!last)
          TextButton(
            key: const Key('guide_skip'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.ink70,
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            onPressed: guide.close,
            child: Text(l10n.guideSkip),
          )
        else
          const SizedBox.shrink(),
        Wrap(
          spacing: 4,
          children: [
            if (guide.canGoBack)
              TextButton(
                key: const Key('guide_back'),
                style: TextButton.styleFrom(foregroundColor: AppColors.onSurface),
                onPressed: guide.back,
                child: Text(l10n.guideBack),
              ),
            TextButton(
              key: const Key('guide_next'),
              style: TextButton.styleFrom(
                backgroundColor: AppColors.onSurface,
                foregroundColor: AppColors.base,
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              onPressed: guide.next,
              child: Text(last ? l10n.guideFinish : l10n.guideNext),
            ),
          ],
        ),
      ],
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Material(
        key: const Key('guide_card'),
        color: AppTheme.surface,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: AppColors.ink(0.18)),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            const padding = EdgeInsets.fromLTRB(18, 14, 18, 10);
            // Los botones quedan siempre a la vista y sólo se desplaza el texto,
            // salvo que no quepan ni ellos.
            if (constraints.maxHeight < 90 + MediaQuery.textScalerOf(context).scale(75)) {
              return SingleChildScrollView(
                padding: padding,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [message, const SizedBox(height: 10), buttons],
                ),
              );
            }
            return Padding(
              padding: padding,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(child: SingleChildScrollView(child: message)),
                  const SizedBox(height: 10),
                  buttons,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AnimatedScrim extends StatelessWidget {
  final Rect? hole;
  final bool passThrough;
  final Duration duration;

  const _AnimatedScrim({required this.hole, required this.passThrough, required this.duration});

  @override
  Widget build(BuildContext context) {
    final target = hole;
    if (target == null || duration == Duration.zero) return _Scrim(hole: target, passThrough: passThrough);
    return TweenAnimationBuilder<Rect?>(
      tween: RectTween(begin: target.inflate(18), end: target),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, rect, __) => _Scrim(hole: rect, passThrough: passThrough),
    );
  }
}

class _Scrim extends LeafRenderObjectWidget {
  final Rect? hole;
  final bool passThrough;

  const _Scrim({required this.hole, required this.passThrough});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderScrim(hole, passThrough);

  @override
  void updateRenderObject(BuildContext context, _RenderScrim renderObject) => renderObject
    ..hole = hole
    ..passThrough = passThrough;
}

class _RenderScrim extends RenderBox {
  _RenderScrim(this._hole, this.passThrough);

  Rect? _hole;
  set hole(Rect? value) {
    if (value == _hole) return;
    _hole = value;
    markNeedsPaint();
  }

  bool passThrough;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (passThrough && (_hole?.contains(position) ?? false)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final dim = Paint()..color = const Color(0xC7000000);
    final bounds = offset & size;
    final hole = _hole?.shift(offset);
    if (hole == null) {
      context.canvas.drawRect(bounds, dim);
      return;
    }
    final rounded = RRect.fromRectAndRadius(hole, const Radius.circular(12));
    context.canvas
      ..drawDRRect(RRect.fromRectAndRadius(bounds, Radius.zero), rounded, dim)
      ..drawRRect(
        rounded,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.onSurface,
      );
  }
}
