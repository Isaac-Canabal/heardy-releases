import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/skin_provider.dart';
import '../theme/app_theme.dart';
import 'skin.dart';

/// El `ThemeData` del tema activo. La tipografía que elige el usuario sólo vale
/// en el original.
ThemeData skinThemeData(SkinProvider skins, {String? originalFont}) {
  if (skins.isOriginal) return AppTheme.theme(fontFamily: originalFont);
  final type = skins.typography;
  return skins.skin.theme(
    AppTheme.theme(fontFamily: type.body, displayFont: type.display ?? type.body),
    skins.options,
  );
}

/// Lo que dibuja el tema activo, o el diseño original si no tiene el suyo. Se
/// reconstruye solo al cambiar de tema, también en una ruta ya abierta.
class SkinSlot extends StatelessWidget {
  final Widget? Function(BuildContext context, HeardySkin skin) skinned;
  final WidgetBuilder original;

  const SkinSlot({super.key, required this.skinned, required this.original});

  @override
  Widget build(BuildContext context) {
    // Nulo en las pruebas que montan una pantalla suelta.
    final skin = context.watch<SkinProvider?>()?.skin;
    return (skin == null ? null : skinned(context, skin)) ?? original(context);
  }
}

/// Redibuja todo lo que hay debajo cuando cambia el tema o una de sus opciones.
/// Los colores compartidos son estáticos (`AppTheme`, `AppColors`): una pantalla
/// ya construida que no dependa del `Theme` seguiría con los de antes. Sólo
/// marca los elementos: nada pierde su estado ni su desplazamiento.
class SkinRepaint extends StatefulWidget {
  final Widget child;
  const SkinRepaint({super.key, required this.child});

  @override
  State<SkinRepaint> createState() => _SkinRepaintState();
}

class _SkinRepaintState extends State<SkinRepaint> {
  SkinProvider? _provider;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = Provider.of<SkinProvider>(context, listen: false);
    if (identical(provider, _provider)) return;
    _provider?.removeListener(_repaint);
    _provider = provider..addListener(_repaint);
  }

  @override
  void dispose() {
    _provider?.removeListener(_repaint);
    super.dispose();
  }

  void _repaint() {
    void mark(Element element) {
      element.markNeedsBuild();
      element.visitChildren(mark);
    }

    (context as Element).visitChildren(mark);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
