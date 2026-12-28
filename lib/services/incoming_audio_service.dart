import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'external_audio_import.dart';

const String incomingAudioChannelName = 'heardy/incoming_audio';

/// Carpeta de la caché donde el lado nativo deja las copias de lo recibido. Dart
/// solo acepta (y por tanto solo borra) rutas que cuelguen directamente de ella.
const String incomingAudioCacheDir = 'incoming';

const int _maxIncomingEntries = 50;
const int _maxNameLength = 200;

/// Un audio recibido o elegido a mano, aún sin importar. Con [failure] el lado
/// nativo ya lo descartó (por tamaño, por ejemplo) y no hay archivo local.
class IncomingAudioItem {
  const IncomingAudioItem({required this.name, this.path, this.failure, this.deleteWhenDone = false})
      : assert((path == null) != (failure == null), 'o hay archivo o hay fallo');

  /// Nombre que ve el usuario; nunca se usa como ruta.
  final String name;
  final String? path;
  final ExternalImportStatus? failure;

  /// El archivo es una copia que creó la app: quien lo procese lo borra al
  /// terminar. Un archivo elegido por el usuario en su disco nunca se borra.
  final bool deleteWhenDone;
}

/// El payload del canal no cumple el contrato. El texto no lleva datos del archivo.
class IncomingAudioFormatException implements Exception {
  const IncomingAudioFormatException(this.reason);
  final String reason;

  @override
  String toString() => 'IncomingAudioFormatException($reason)';
}

final RegExp _controlChars = RegExp(r'[\u0000-\u001f\u007f]');

/// Convierte lo que devuelve el canal nativo en elementos tipados. Lanza
/// [IncomingAudioFormatException] ante cualquier cosa fuera del contrato: la
/// lista viene de otra app y se valida entera antes de tocar nada.
///
/// Cada entrada es `{name, path}` (copia local hecha en la carpeta
/// [incomingAudioCacheDir]) o `{name, error}` con `error` en `tooLarge` o
/// `unreadable`.
List<IncomingAudioItem> parseIncomingAudioPayload(Object? raw) {
  if (raw is! List) throw const IncomingAudioFormatException('payload');
  if (raw.length > _maxIncomingEntries) throw const IncomingAudioFormatException('demasiadas entradas');
  final items = <IncomingAudioItem>[];
  for (final entry in raw) {
    if (entry is! Map) throw const IncomingAudioFormatException('entrada');
    final rawName = entry['name'];
    if (rawName is! String) throw const IncomingAudioFormatException('name');
    var name = rawName.replaceAll(_controlChars, '').trim();
    if (name.length > _maxNameLength) name = name.substring(0, _maxNameLength);
    final path = entry['path'];
    final error = entry['error'];
    if ((path == null) == (error == null)) throw const IncomingAudioFormatException('path/error');
    if (path != null) {
      if (path is! String || path.isEmpty || !_isIncomingCopy(path)) {
        throw const IncomingAudioFormatException('path');
      }
      items.add(IncomingAudioItem(name: name, path: path, deleteWhenDone: true));
      continue;
    }
    final status = switch (error) {
      'tooLarge' => ExternalImportStatus.tooLarge,
      'unreadable' => ExternalImportStatus.unreadable,
      _ => throw const IncomingAudioFormatException('error'),
    };
    items.add(IncomingAudioItem(name: name, failure: status));
  }
  return items;
}

// Kotlin siempre devuelve rutas POSIX, aunque el código corra en pruebas de Windows.
bool _isIncomingCopy(String path) =>
    p.posix.isAbsolute(path) &&
    !path.split('/').contains('..') &&
    p.posix.basename(p.posix.dirname(path)) == incomingAudioCacheDir;

/// Recibe de Android los audios que otras apps abren o comparten con Heardy.
/// El lado nativo copia cada `content://` a la caché (con tope de tamaño) y
/// aquí solo se piden esas copias: una vez al arrancar y cada vez que llega un
/// intent nuevo con la app abierta. En otras plataformas no hace nada.
class IncomingAudioService {
  IncomingAudioService({MethodChannel? channel, bool? supported})
      : _channel = channel ?? const MethodChannel(incomingAudioChannelName),
        _supported = supported ?? Platform.isAndroid;

  final MethodChannel _channel;
  final bool _supported;
  Future<void> _tail = Future<void>.value();
  Future<void> Function(List<IncomingAudioItem> items)? _onItems;

  /// Pide y consume lo pendiente. Nunca lanza: un payload fuera de contrato, un
  /// error del canal o la falta del plugin equivalen a "no hay nada".
  Future<List<IncomingAudioItem>> takePending() async {
    if (!_supported) return const [];
    try {
      return parseIncomingAudioPayload(await _channel.invokeMethod<Object?>('takePending'));
    } on IncomingAudioFormatException catch (e) {
      print('Audio recibido: payload inválido (${e.reason})');
    } on PlatformException catch (e) {
      print('Audio recibido: falló el canal (${e.code})');
    } on MissingPluginException {
      print('Audio recibido: canal no disponible');
    }
    return const [];
  }

  /// Registra quien procesa cada tanda y escucha los intents que lleguen con la
  /// app ya abierta. Las tandas se procesan de una en una.
  void start(Future<void> Function(List<IncomingAudioItem> items) onItems) {
    if (!_supported) return;
    _onItems = onItems;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'pending') unawaited(pump());
      return null;
    });
  }

  /// Procesa lo que haya pendiente, después de lo que ya esté en curso.
  Future<void> pump() {
    final run = _tail.then((_) async {
      final onItems = _onItems;
      if (onItems == null) return;
      final items = await takePending();
      if (items.isEmpty) return;
      try {
        await onItems(items);
      } catch (e) {
        print('Audio recibido: falló el procesado (${e.runtimeType})');
      }
    });
    _tail = run;
    return run;
  }
}
