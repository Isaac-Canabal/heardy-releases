import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../providers/update_gate_provider.dart';

enum CloseAction {
  /// El diálogo "¿Minimizar a la bandeja o cerrar Heardy?".
  askUser,

  /// Cerrar sin preguntar.
  quitNow,
}

/// Con la puerta de actualización obligatoria activa, todo el árbol de la app
/// (incluido el diálogo de cierre, que se abre en el `Navigator` raíz) queda
/// bajo su `IgnorePointer`: preguntar dejaría una ventana que solo se cierra
/// con el Administrador de tareas. Se cierra directo.
CloseAction closeActionFor({required bool gateBlocked}) =>
    gateBlocked ? CloseAction.quitNow : CloseAction.askUser;

/// `false` si no hay contexto o el `UpdateGateProvider` no está en el árbol:
/// sin certeza se conserva el comportamiento de siempre (preguntar).
bool isUpdateGateBlockedIn(BuildContext? context) {
  if (context == null) return false;
  try {
    return Provider.of<UpdateGateProvider>(context, listen: false).blocked;
  } catch (_) {
    return false;
  }
}
