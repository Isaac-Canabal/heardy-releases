import 'package:flutter/services.dart';

import 'app_log.dart';

const String exitDiagnosticsChannelName = 'heardy/diagnostics';

/// Motivo de un cierre, agrupado por lo que le sirve saber al usuario.
enum ExitKind { lowMemory, crash, notResponding, closedByUser, closedBySystem, closedItself, updated, unknown }

/// Constantes de `ApplicationExitInfo` (Android 11+).
ExitKind exitKindFor(int reason) => switch (reason) {
      1 => ExitKind.closedItself,
      3 => ExitKind.lowMemory,
      4 || 5 || 7 => ExitKind.crash,
      6 => ExitKind.notResponding,
      10 || 11 => ExitKind.closedByUser,
      // Señal, uso excesivo de recursos, dependencia caída, otros, congelador:
      // por aquí llegan los cierres del ahorro de batería del fabricante.
      2 || 9 || 12 || 13 || 14 => ExitKind.closedBySystem,
      8 || 15 || 16 => ExitKind.updated,
      _ => ExitKind.unknown,
    };

/// Qué estaba haciendo la app al cerrarse.
enum ExitMoment { onScreen, musicService, background }

/// `RunningAppProcessInfo`: 100 = en pantalla, 125 = servicio en primer plano.
ExitMoment exitMomentFor(int importance) {
  if (importance <= 100) return ExitMoment.onScreen;
  return importance == 125 ? ExitMoment.musicService : ExitMoment.background;
}

class ExitRecord {
  const ExitRecord({
    required this.reason,
    required this.importance,
    required this.at,
    required this.status,
    required this.description,
  });

  final int reason;
  final int importance;
  final DateTime at;
  final int status;
  final String description;

  ExitKind get kind => exitKindFor(reason);
  ExitMoment get moment => exitMomentFor(importance);

  /// Códigos en bruto, para quien vaya a investigar el cierre.
  String get rawCodes => 'reason=$reason importance=$importance status=$status'
      '${description.isEmpty ? '' : ' "$description"'}';
}

class ExitReport {
  const ExitReport({required this.supported, required this.device, required this.exits});

  static const unavailable = ExitReport(supported: false, device: '', exits: []);

  final bool supported;
  final String device;
  final List<ExitRecord> exits;
}

ExitReport parseExitReport(Object? raw) {
  if (raw is! Map) return ExitReport.unavailable;
  final exits = <ExitRecord>[];
  final rawExits = raw['exits'];
  if (rawExits is List) {
    for (final entry in rawExits) {
      if (entry is! Map) continue;
      final reason = entry['reason'];
      final timestamp = entry['timestamp'];
      if (reason is! int || timestamp is! int) continue;
      final importance = entry['importance'];
      final status = entry['status'];
      final description = entry['description'];
      exits.add(ExitRecord(
        reason: reason,
        importance: importance is int ? importance : 0,
        at: DateTime.fromMillisecondsSinceEpoch(timestamp),
        status: status is int ? status : 0,
        description: description is String ? description : '',
      ));
    }
  }
  final device = raw['device'];
  return ExitReport(
    supported: raw['supported'] == true,
    device: device is String ? device : '',
    exits: exits,
  );
}

/// Lee los cierres que guarda Android. Solo local: nada de esto se envía.
class ExitDiagnostics {
  const ExitDiagnostics();

  static const _channel = MethodChannel(exitDiagnosticsChannelName);

  /// Android arrancó el proceso para el servicio de audio, sin que el usuario
  /// abriera la app. Lo fija `main()`.
  static bool startedWithoutWindow = false;

  Future<ExitReport> read() async {
    try {
      return parseExitReport(await _channel.invokeMethod<Object?>('exitReasons'));
    } catch (e) {
      appLog('No se pudieron leer los cierres (${e.runtimeType})');
      return ExitReport.unavailable;
    }
  }

  Future<bool> openBatterySettings() async {
    try {
      return await _channel.invokeMethod<bool>('openBatterySettings') ?? false;
    } catch (e) {
      appLog('No se pudieron abrir los ajustes de batería (${e.runtimeType})');
      return false;
    }
  }
}
