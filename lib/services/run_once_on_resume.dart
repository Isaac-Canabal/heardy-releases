import 'dart:async';

import 'package:flutter/widgets.dart';

/// Ejecuta una acción una sola vez, la primera vez que la app está visible y
/// activa. En Android el servicio de audio puede arrancar el motor de Flutter
/// sin ninguna ventana (controles multimedia del sistema, Bluetooth): `main()`
/// corre igual, pero restaurar la reproducción, pedir permisos o arrancar un
/// servicio en primer plano tiene que esperar a que el usuario abra la app.
class RunOnceOnResume with WidgetsBindingObserver {
  RunOnceOnResume(this._action);

  final FutureOr<void> Function() _action;
  bool _done = false;

  bool get done => _done;

  void attach(WidgetsBinding binding) {
    binding.addObserver(this);
    final state = binding.lifecycleState;
    if (state != null) didChangeAppLifecycleState(state);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_done || state != AppLifecycleState.resumed) return;
    _done = true;
    WidgetsBinding.instance.removeObserver(this);
    _action();
  }
}
