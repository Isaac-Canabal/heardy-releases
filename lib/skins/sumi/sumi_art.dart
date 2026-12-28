import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// Tintas de un trazo, en el orden en que las escribe el taller
/// (test/skins/sumi/taller/empaca.py).
enum SumiPlate { ink, cut, field, sun, seal }

class SumiStroke {
  final SumiPlate plate;
  final ui.Path path;
  const SumiStroke(this.plate, this.path);
}

class SumiInks {
  final Color ink, cut, field, sun, seal;
  const SumiInks({required this.ink, required this.cut, required this.field, required this.sun, required this.seal});

  Color of(SumiPlate plate) => switch (plate) {
        SumiPlate.ink => ink,
        SumiPlate.cut => cut,
        SumiPlate.field => field,
        SumiPlate.sun => sun,
        SumiPlate.seal => seal,
      };

  @override
  bool operator ==(Object other) =>
      other is SumiInks &&
      other.ink == ink &&
      other.cut == cut &&
      other.field == field &&
      other.sun == sun &&
      other.seal == seal;
  @override
  int get hashCode => Object.hash(ink, cut, field, sun, seal);
}

/// Medidas de una estampa sobre su lámina de 400 x 440.
class SumiPrintSpec {
  final double sunX, sunY, sunRadius;
  final bool disc;
  final double plantX, plantY, plantScale, plantMirror, plantTurn;
  final double horizon;

  SumiPrintSpec._(List<double> m)
      : sunX = m[0],
        sunY = m[1],
        sunRadius = m[2],
        disc = m[3] == 1,
        plantX = m[4],
        plantY = m[5],
        plantScale = m[6],
        plantMirror = m[7],
        plantTurn = m[8] * math.pi / 180,
        horizon = m[9];

  /// El sol recorre la estampa: nace y se pone en su horizonte. [t] de 0 a 1.
  ({double x, double y, double radius}) sunAt(double t) {
    final p = t.isFinite ? t.clamp(0.0, 1.0) : 0.0;
    final h = math.min(horizon, 372.0);
    final radius = sunRadius * (disc ? .8 : .74);
    // A mediodía el disco entero sigue dentro de la estampa.
    final top = math.max(66.0, radius * 1.06);
    return (x: 48 + 304 * p, y: h + 14 - (h + 14 - top) * math.sin(math.pi * p), radius: radius);
  }
}

/// Las estampas talladas, leídas una vez y trazadas a medida que hacen falta.
/// Van sin color: el papel, la estación y el campo se eligen al imprimir.
class SumiArt {
  SumiArt._(this._groups);

  static const asset = 'assets/skins/sumi/grabados.bin';
  static final ValueNotifier<SumiArt?> ready = ValueNotifier(null);
  static Future<void>? _loading;

  static Future<void> load() => _loading ??= () async {
        try {
          final data = await rootBundle.load(asset);
          ready.value = SumiArt.parse(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
        } catch (e) {
          _loading = null;
          debugPrint('Sumi: no se pudieron leer los grabados: $e');
        }
      }();

  final Map<String, ({double scale, List<double> meta, Uint8List body})> _groups;
  final Map<String, List<SumiStroke>> _decoded = HashMap();
  final Map<String, SumiPrintSpec> _specs = HashMap();

  Iterable<String> get names => _groups.keys;

  factory SumiArt.parse(Uint8List bytes) {
    if (bytes.length < 6 || ascii.decode(bytes.sublist(0, 5), allowInvalid: true) != 'SUMI1') {
      throw const FormatException('grabados.bin no reconocido');
    }
    final r = _Reader(bytes, 5);
    final groups = <String, ({double scale, List<double> meta, Uint8List body})>{};
    final count = r.uint();
    for (var i = 0; i < count; i++) {
      final name = utf8.decode(r.take(r.uint()));
      final scale = r.uint().toDouble();
      final meta = [for (var n = r.uint(); n > 0; n--) r.sint() / 100];
      groups[name] = (scale: scale, meta: meta, body: r.take(r.uint()));
    }
    return SumiArt._(groups);
  }

  List<SumiStroke> strokes(String name) => _decoded[name] ??= _decode(name);

  SumiPrintSpec spec(String print) => _specs[print] ??= SumiPrintSpec._(_groups['fondo/$print']!.meta);

  List<SumiStroke> _decode(String name) {
    final group = _groups[name];
    if (group == null) return const [];
    final r = _Reader(group.body, 0);
    return [
      for (var n = r.uint(); n > 0; n--) SumiStroke(SumiPlate.values[r.byte()], _path(r, group.scale)),
    ];
  }

  static ui.Path _path(_Reader r, double scale) {
    final path = ui.Path();
    for (var n = r.uint(); n > 0; n--) {
      final count = r.uint();
      final points = <Offset>[];
      var x = 0, y = 0;
      for (var i = 0; i < count; i++) {
        x += r.sint();
        y += r.sint();
        points.add(Offset(x / scale, y / scale));
      }
      path.addPolygon(points, true);
    }
    return path;
  }

  void paint(Canvas canvas, String name, SumiInks inks) {
    final paint = Paint()..isAntiAlias = true;
    for (final stroke in strokes(name)) {
      canvas.drawPath(stroke.path, paint..color = inks.of(stroke.plate));
    }
  }

  void paintSun(Canvas canvas, String print, SumiInks inks, {double? progress}) {
    final s = spec(print);
    final sun = progress == null ? (x: s.sunX, y: s.sunY, radius: s.sunRadius) : s.sunAt(progress);
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(-600, -600, 1000, s.horizon))
      ..translate(sun.x, sun.y)
      ..scale(sun.radius / 100);
    paint(canvas, s.disc ? 'disco' : 'sol', inks);
    canvas.restore();
  }

  void paintFront(Canvas canvas, String print, String season, SumiInks inks) {
    final s = spec(print);
    canvas
      ..save()
      ..translate(s.plantX, s.plantY)
      ..rotate(s.plantTurn)
      ..scale(s.plantScale * s.plantMirror, s.plantScale);
    paint(canvas, 'planta/$season', inks);
    canvas.restore();
    paint(canvas, 'frente/$print', inks);
  }
}

class _Reader {
  _Reader(this._b, this._i);
  final Uint8List _b;
  int _i;

  int byte() => _b[_i++];

  int uint() {
    var value = 0, shift = 0;
    while (true) {
      final b = _b[_i++];
      value |= (b & 127) << shift;
      if (b < 128) return value;
      shift += 7;
    }
  }

  int sint() {
    final v = uint();
    return v.isEven ? v >> 1 : -((v + 1) >> 1);
  }

  Uint8List take(int n) => Uint8List.sublistView(_b, _i, _i += n);
}
