import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Opciones propias de un tema: un objeto JSON con lecturas tipadas. Un valor
/// que falta, de otro tipo o de una versión futura da siempre el predeterminado,
/// nunca una excepción.
@immutable
class SkinOptions {
  final Map<String, Object?> _values;
  const SkinOptions([this._values = const {}]);

  factory SkinOptions.decode(Object? stored) {
    if (stored is! String) return const SkinOptions();
    try {
      final json = jsonDecode(stored);
      return json is Map<String, dynamic> ? SkinOptions(Map.unmodifiable(json)) : const SkinOptions();
    } on FormatException {
      return const SkinOptions();
    }
  }

  String encode() => jsonEncode(_values);

  /// Una copia con [key] cambiada; null la devuelve a su valor predeterminado.
  /// Los enum se guardan por nombre.
  SkinOptions copyWith(String key, Object? value) {
    final next = Map<String, Object?>.of(_values)..remove(key);
    if (value != null) next[key] = _plain(value);
    return SkinOptions(Map.unmodifiable(next));
  }

  static Object? _plain(Object? value) => switch (value) {
        Enum() => value.name,
        Iterable() => [for (final v in value) _plain(v)],
        Map() => {for (final e in value.entries) '${_plain(e.key)}': _plain(e.value)},
        _ => value,
      };

  bool flag(String key, {bool or = false}) => switch (_values[key]) { final bool v => v, _ => or };

  T choice<T extends Enum>(String key, List<T> values, {required T or}) {
    final name = _values[key];
    for (final value in values) {
      if (value.name == name) return value;
    }
    return or;
  }

  double number(String key, {required double or, double min = double.negativeInfinity, double max = double.infinity}) =>
      switch (_values[key]) { final num v => v.toDouble().clamp(min, max), _ => or };

  int integer(String key, {required int or, int? min, int? max}) {
    final value = _values[key];
    if (value is! int) return or;
    if (min != null && value < min) return min;
    if (max != null && value > max) return max;
    return value;
  }

  String text(String key, {String or = ''}) => switch (_values[key]) { final String v => v, _ => or };

  List<String> texts(String key) => switch (_values[key]) {
        final List<Object?> v => [...v.whereType<String>()],
        _ => const [],
      };

  /// Estructuras propias (p. ej. la rejilla del panel de Bastidor). Quien la lea
  /// valida lo que hay dentro.
  Map<String, Object?> object(String key) => switch (_values[key]) {
        final Map<Object?, Object?> v => {for (final e in v.entries) '${e.key}': e.value},
        _ => const {},
      };

  @override
  bool operator ==(Object other) => other is SkinOptions && other.encode() == encode();

  @override
  int get hashCode => encode().hashCode;
}
