import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:audio_service/audio_service.dart';

/// Servicio para persistir y restaurar el estado de reproducción
/// Soluciona el problema de pérdida de estado al cerrar completamente la app
class PlaybackStateService {
  /// Todo el estado en una sola clave: en Android cada `set*` reescribe el
  /// archivo de preferencias entero, y esto se guarda mientras suena la música.
  static const _stateKey = 'playback_state';

  // Formato de la 1.2.8 y anteriores: se lee si no hay estado nuevo.
  static const _playingStateKey = 'playing_state';
  static const _currentMediaIdKey = 'current_media_id';
  static const _currentPositionKey = 'current_position';
  static const _queueDataKey = 'queue_data';
  static const _queueOriginalKey = 'queue_original_ids';
  static const _shuffleModeKey = 'shuffle_mode';
  static const _speedKey = 'playback_speed';
  static const _playlistIdKey = 'playlist_id';
  static const _legacyKeys = [
    _playingStateKey,
    _currentMediaIdKey,
    _currentPositionKey,
    _queueDataKey,
    _queueOriginalKey,
    _shuffleModeKey,
    _speedKey,
    _playlistIdKey,
  ];
  static const _volumeKey = 'player_volume';

  static final PlaybackStateService _instance = PlaybackStateService._internal();
  factory PlaybackStateService() => _instance;
  PlaybackStateService._internal();

  /// Guarda el estado actual de reproducción
  static Future<void> saveState({
    required bool isPlaying,
    required String? currentMediaId,
    required Duration position,
    required List<MediaItem> queue,
    required AudioServiceShuffleMode shuffleMode,
    required double speed,
    String? playlistId,
    List<String>? originalQueueIds,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _stateKey,
        jsonEncode({
          'isPlaying': isPlaying,
          'mediaId': currentMediaId ?? '',
          'positionMs': position.inMilliseconds,
          'queue': [for (final item in queue) item.id],
          // Orden de antes de barajar: sin él, apagar el aleatorio tras
          // reiniciar no podría devolver la cola a su orden real.
          if (originalQueueIds != null) 'originalQueue': originalQueueIds,
          'shuffle': shuffleMode.name,
          'speed': speed,
          'playlistId': playlistId ?? '',
        }),
      );
      await _removeLegacy(prefs);
    } catch (e) {
      print('Error guardando estado de reproducción: $e');
    }
  }

  static Future<void> _removeLegacy(SharedPreferences prefs) async {
    for (final key in _legacyKeys) {
      if (prefs.containsKey(key)) await prefs.remove(key);
    }
  }

  static Map<String, dynamic> _readLegacy(SharedPreferences prefs) => {
        'isPlaying': prefs.getBool(_playingStateKey),
        'mediaId': prefs.getString(_currentMediaIdKey),
        'positionMs': prefs.getInt(_currentPositionKey),
        'queue': prefs.getStringList(_queueDataKey),
        'originalQueue': prefs.getStringList(_queueOriginalKey),
        'shuffle': prefs.getString(_shuffleModeKey),
        'speed': prefs.getDouble(_speedKey),
        'playlistId': prefs.getString(_playlistIdKey),
      };

  /// Restaura el estado de reproducción guardado
  static Future<Map<String, dynamic>?> restoreState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      final raw = prefs.getString(_stateKey);
      final saved = raw == null ? _readLegacy(prefs) : jsonDecode(raw) as Map<String, dynamic>;
      final playingState = saved['isPlaying'] as bool?;
      final currentMediaId = saved['mediaId'] as String?;
      final positionMs = saved['positionMs'] as int?;
      final queueIds = (saved['queue'] as List?)?.cast<String>().toList();
      final originalQueueIds = (saved['originalQueue'] as List?)?.cast<String>().toList();
      final shuffleModeStr = saved['shuffle'] as String?;
      final speed = (saved['speed'] as num?)?.toDouble();
      final playlistId = saved['playlistId'] as String?;

      if (playingState == null || currentMediaId == null) {
        print('No hay estado de reproducción guardado');
        return null;
      }
      
      if (currentMediaId.isEmpty || queueIds == null || queueIds.isEmpty) {
        print('Estado de reproducción inválido o incompleto');
        await clearState();
        return null;
      }
      
      print('Estado de reproducción restaurado: ${playingState ? "PLAYING" : "PAUSED"}, position: ${positionMs}ms');
      
      return {
        'isPlaying': playingState,
        'currentMediaId': currentMediaId,
        'position': Duration(milliseconds: positionMs ?? 0),
        'queueIds': queueIds,
        'originalQueueIds': originalQueueIds,
        'shuffleModeStr': shuffleModeStr,
        'speed': speed,
        'playlistId': playlistId,
      };
    } catch (e) {
      print('Error restaurando estado de reproducción: $e');
      return null;
    }
  }

  /// El volumen es independiente del resto del estado: no se borra con
  /// `clearState` (que la cola quede inválida no es motivo para subir el
  /// volumen de golpe la próxima vez).
  static Future<void> saveVolume(double volume) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_volumeKey, volume);
    } catch (e) {
      print('Error guardando el volumen: $e');
    }
  }

  static Future<double?> restoreVolume() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getDouble(_volumeKey);
    } catch (e) {
      print('Error restaurando el volumen: $e');
      return null;
    }
  }

  /// Limpia el estado guardado (cuando no es relevante)
  static Future<void> clearState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_stateKey);
      await _removeLegacy(prefs);
      print('Estado de reproducción limpiado');
    } catch (e) {
      print('Error limpiando estado de reproducción: $e');
    }
  }

  /// Verifica si hay un estado guardado válido
  static Future<bool> hasValidState() async {
    final state = await restoreState();
    return state != null;
  }
}