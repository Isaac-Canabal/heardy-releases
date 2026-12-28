import 'dart:math' as math;
import 'dart:ui';

/// Mancha de tinta simétrica, única para cada canción (100x100): metabolas
/// reflejadas y su contorno por «marching squares». La misma semilla da siempre
/// la misma mancha.
class GotaBlob {
  const GotaBlob(this.path, this.tone);

  final Path path;

  /// 0 suave, 1 acento, 2 claro.
  final int tone;

  static final _cache = <String, GotaBlob>{};
  static const _cacheLimit = 400;

  factory GotaBlob.of(String seed) {
    final known = _cache.remove(seed);
    if (known != null) return _cache[seed] = known;
    if (_cache.length >= _cacheLimit) _cache.remove(_cache.keys.first);
    return _cache[seed] = _build(seed);
  }

  static const _cases = <int, List<String>>{
    1: ['lb'], 2: ['br'], 3: ['lr'], 4: ['rt'], 5: ['lt', 'rb'], 6: ['bt'], 7: ['lt'], //
    8: ['tl'], 9: ['tb'], 10: ['tr', 'bl'], 11: ['tr'], 12: ['rl'], 13: ['rb'], 14: ['bl'],
  };

  static GotaBlob _build(String seed) {
    var s = 7;
    for (final c in seed.codeUnits) {
      s = (s * 31 + c) & 0xFFFFFFFF;
    }
    double random() {
      s = ((s ^ (s >> 13)) * 1597334677 + 1013904223) & 0xFFFFFFFF;
      return s / 4294967296;
    }

    for (var i = 0; i < 5; i++) {
      random();
    }
    const n = 60;
    final balls = <(double, double, double)>[];
    for (var i = 0; i < 4; i++) {
      balls.add((0, -.6 + i * .36 + random() * .14, .05 + random() * .1));
    }
    for (var i = 0; i < 9; i++) {
      final angle = random() * math.pi - math.pi / 2, q = .22 + random() * .6;
      final x = math.cos(angle) * q, y = math.sin(angle) * q, r = .045 + random() * .115;
      balls
        ..add((x, y, r))
        ..add((-x, y, r));
    }
    double field(int i, int j) {
      final x = (i / n - .5) * 2, y = (j / n - .5) * 2;
      var q = 0.0;
      for (final (a, b, r) in balls) {
        q += r * r / ((x - a) * (x - a) + (y - b) * (y - b) + .0005);
      }
      return q - .92 - math.max(0, math.sqrt(x * x + y * y) - .84) * 12;
    }

    final grid = [
      for (var j = 0; j <= n; j++) [for (var i = 0; i <= n; i++) field(i, j)],
    ];
    (int, int) key(Offset p) => ((p.dx * 1000).round(), (p.dy * 1000).round());
    final segments = <(int, int), (Offset, Offset)>{};
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < n; i++) {
        final a = grid[j][i], b = grid[j][i + 1], c = grid[j + 1][i + 1], d = grid[j + 1][i];
        final kind = (a > 0 ? 8 : 0) + (b > 0 ? 4 : 0) + (c > 0 ? 2 : 0) + (d > 0 ? 1 : 0);
        for (final pair in _cases[kind] ?? const <String>[]) {
          Offset edge(String side) => switch (side) {
                't' => Offset(i + a / (a - b), j.toDouble()),
                'r' => Offset(i + 1.0, j + b / (b - c)),
                'b' => Offset(i + d / (d - c), j + 1.0),
                _ => Offset(i.toDouble(), j + a / (a - d)),
              };
          final from = edge(pair[0]);
          segments[key(from)] = (from, edge(pair[1]));
        }
      }
    }
    final path = Path()..fillType = PathFillType.evenOdd;
    while (segments.isNotEmpty) {
      final points = <Offset>[];
      var at = segments.keys.first;
      while (true) {
        final segment = segments.remove(at);
        if (segment == null) break;
        points.add(segment.$1 * (100 / n));
        at = key(segment.$2);
      }
      if (points.length < 8) continue;
      final q = [for (var i = 0; i < points.length; i += 2) points[i]];
      final start = (q.last + q.first) / 2;
      path.moveTo(start.dx, start.dy);
      for (var i = 0; i < q.length; i++) {
        final mid = (q[i] + q[(i + 1) % q.length]) / 2;
        path.quadraticBezierTo(q[i].dx, q[i].dy, mid.dx, mid.dy);
      }
      path.close();
    }
    return GotaBlob(path, s % 3);
  }
}
