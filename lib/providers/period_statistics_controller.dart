import 'package:flutter/foundation.dart';

import '../services/period_statistics.dart';

typedef PeriodStatisticsLoader = Future<PeriodStatistics> Function({
  required StatsPeriod period,
  required DateTime anchor,
  required DateTime now,
});

Future<PeriodStatistics> _load({required StatsPeriod period, required DateTime anchor, required DateTime now}) =>
    loadPeriodStatistics(period: period, anchor: anchor, now: now);

/// Qué periodo se mira en una pantalla de estadísticas y sus datos. Local a la
/// pantalla: se crea en su `initState` y se desecha con ella.
class PeriodStatisticsController extends ChangeNotifier {
  PeriodStatisticsController({
    StatsPeriod period = StatsPeriod.day,
    PeriodStatisticsLoader loader = _load,
    DateTime Function() clock = DateTime.now,
  })  : _period = period,
        _loader = loader,
        _clock = clock {
    _anchor = _clock();
  }

  final PeriodStatisticsLoader _loader;
  final DateTime Function() _clock;
  StatsPeriod _period;
  late DateTime _anchor;
  PeriodStatistics? _data;
  bool _loading = false;
  bool _failed = false;
  int? _selectedBar;
  int _generation = 0;
  bool _disposed = false;

  StatsPeriod get period => _period;

  /// Los del periodo anterior siguen aquí mientras llegan los nuevos.
  PeriodStatistics? get data => _data;
  bool get loading => _loading;
  bool get failed => _failed;

  /// La barra tocada, para mostrar su valor; null si ninguna.
  int? get selectedBar => _selectedBar;

  DateTime get now => _clock();
  DateTime get periodStart => statsRange(_period, _anchor).start;
  bool get isCurrent => statsRange(_period, _anchor).start == statsRange(_period, _clock()).start;
  bool get canGoNext => !isCurrent;

  Future<void> load() async {
    final generation = ++_generation;
    _loading = true;
    _failed = false;
    _notify();
    PeriodStatistics? data;
    try {
      data = await _loader(period: _period, anchor: _anchor, now: _clock());
    } catch (e) {
      debugPrint('Estadísticas: ${e.runtimeType}');
    }
    // Un periodo pedido después de este gana.
    if (_disposed || generation != _generation) return;
    _loading = false;
    _failed = data == null;
    _data = data ?? _data;
    _notify();
  }

  /// Cambiar entre día, semana y mes vuelve siempre al actual.
  Future<void> setPeriod(StatsPeriod period) {
    if (period == _period) return Future.value();
    _period = period;
    _anchor = _clock();
    _selectedBar = null;
    return load();
  }

  Future<void> previous() => _move(-1);
  Future<void> next() => canGoNext ? _move(1) : Future.value();

  Future<void> _move(int delta) {
    _anchor = shiftPeriod(_period, _anchor, delta);
    _selectedBar = null;
    return load();
  }

  void selectBar(int? index) {
    final next = index == _selectedBar ? null : index;
    if (next == _selectedBar) return;
    _selectedBar = next;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
