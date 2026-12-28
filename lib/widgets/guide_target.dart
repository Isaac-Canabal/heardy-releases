import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/guide.dart';
import '../providers/guide_controller.dart';

/// Marca [child] como algo que una guía puede resaltar. Sin [GuideController]
/// en el árbol (pruebas de pantallas sueltas) no hace nada.
class GuideTarget extends StatefulWidget {
  final GuideTargetId id;
  final Widget child;

  const GuideTarget(this.id, {super.key, required this.child});

  @override
  State<GuideTarget> createState() => _GuideTargetState();
}

class _GuideTargetState extends State<GuideTarget> with _AnchorMixin {
  @override
  Object get anchorId => widget.id;
  @override
  Widget build(BuildContext context) => widget.child;
}

/// Marca la lista en la que viven objetivos que pueden no estar construidos aún.
class GuideScrollArea extends StatefulWidget {
  final GuideAreaId id;
  final Widget child;

  const GuideScrollArea(this.id, {super.key, required this.child});

  @override
  State<GuideScrollArea> createState() => _GuideScrollAreaState();
}

class _GuideScrollAreaState extends State<GuideScrollArea> with _AnchorMixin {
  @override
  Object get anchorId => widget.id;
  @override
  Widget build(BuildContext context) => widget.child;
}

mixin _AnchorMixin<T extends StatefulWidget> on State<T> implements GuideAnchor {
  Object get anchorId;
  GuideController? _guides;

  @override
  void initState() {
    super.initState();
    _guides = context.read<GuideController?>();
    _guides?.register(anchorId, this);
  }

  @override
  void dispose() {
    _guides?.unregister(anchorId, this);
    super.dispose();
  }

  /// Entre `deactivate` y `dispose` sigue montado, pero consultar su contexto
  /// falla: pasa cuando un paso de la guía cierra la ruta del control.
  bool _active = true;

  @override
  void activate() {
    super.activate();
    _active = true;
  }

  @override
  void deactivate() {
    _active = false;
    super.deactivate();
  }

  @override
  BuildContext get anchorContext => context;

  /// Montado no basta: las pestañas ocultas y las rutas de debajo siguen
  /// montadas y con un rectángulo válido.
  @override
  bool get isShown {
    if (!mounted || !_active) return false;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize || box.size.isEmpty) return false;
    if (!Visibility.of(context)) return false;
    BuildContext? inner = context;
    while (inner != null) {
      final route = ModalRoute.of(inner);
      if (route == null) return true;
      if (!route.isCurrent) return false;
      inner = route.navigator?.context;
    }
    return true;
  }
}
