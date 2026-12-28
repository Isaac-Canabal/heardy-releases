import 'dart:math' as math;

/// Las piezas que se pueden atornillar al panel.
enum RackPiece {
  cover,
  title,
  transport,
  wave,
  dial,
  lyrics,
  queue,
  switches,
  eq,
  sleep,
  speed,
  volume,
  today,
  week,
  mixer,
  link,
  inbox,
  folder,
}

/// Lo que mide cada pieza, en columnas y filas.
class PieceSpec {
  final int minW, minH, maxW, maxH, defW, defH;
  const PieceSpec(this.minW, this.minH, this.maxW, this.maxH, this.defW, this.defH);
}

/// Los anchos máximos son los del panel ancho; en uno de cuatro columnas el tope
/// es el propio panel.
const Map<RackPiece, PieceSpec> kPieceSpecs = {
  RackPiece.cover: PieceSpec(2, 2, 8, 10, 2, 3),
  RackPiece.title: PieceSpec(2, 1, 8, 2, 4, 1),
  RackPiece.transport: PieceSpec(2, 1, 8, 3, 4, 2),
  RackPiece.wave: PieceSpec(2, 1, 8, 4, 4, 2),
  RackPiece.dial: PieceSpec(2, 4, 4, 6, 2, 4),
  RackPiece.lyrics: PieceSpec(2, 1, 8, 12, 4, 3),
  RackPiece.queue: PieceSpec(2, 2, 8, 12, 4, 4),
  RackPiece.switches: PieceSpec(1, 1, 8, 4, 4, 1),
  RackPiece.eq: PieceSpec(4, 3, 8, 6, 4, 4),
  RackPiece.sleep: PieceSpec(2, 1, 4, 2, 2, 1),
  RackPiece.speed: PieceSpec(2, 1, 4, 2, 2, 1),
  RackPiece.volume: PieceSpec(2, 1, 8, 1, 4, 1),
  RackPiece.today: PieceSpec(2, 1, 4, 2, 2, 1),
  RackPiece.week: PieceSpec(2, 2, 8, 4, 4, 3),
  RackPiece.mixer: PieceSpec(2, 1, 8, 1, 4, 1),
  RackPiece.link: PieceSpec(2, 1, 8, 1, 4, 1),
  RackPiece.inbox: PieceSpec(2, 1, 4, 2, 2, 1),
  RackPiece.folder: PieceSpec(2, 2, 8, 5, 2, 3),
};

const String _folderPrefix = 'folder:';

/// Un módulo montado: qué es, en qué columna y cuánto ocupa. La fila no se
/// guarda: sale de apilarlos, y por eso nunca quedan unos encima de otros.
class RackSlot {
  /// El nombre de la pieza, o `folder:<id>` para una carpeta concreta. Es único
  /// dentro de un panel.
  final String id;
  final int x, w, h;
  const RackSlot(this.id, this.x, this.w, this.h);
  RackSlot.of(RackPiece piece, this.x, this.w, this.h) : id = piece.name;

  static String folderId(String playlistId) => '$_folderPrefix$playlistId';

  static RackPiece? pieceOf(String id) {
    if (id.startsWith(_folderPrefix)) return id.length > _folderPrefix.length ? RackPiece.folder : null;
    for (final p in RackPiece.values) {
      if (p != RackPiece.folder && p.name == id) return p;
    }
    return null;
  }

  RackPiece get piece => pieceOf(id)!;
  String? get playlistId => id.startsWith(_folderPrefix) ? id.substring(_folderPrefix.length) : null;

  RackSlot copyWith({int? x, int? w, int? h}) => RackSlot(id, x ?? this.x, w ?? this.w, h ?? this.h);

  Map<String, Object> toJson() => {'i': id, 'x': x, 'w': w, 'h': h};

  @override
  bool operator ==(Object other) =>
      other is RackSlot && other.id == id && other.x == x && other.w == w && other.h == h;
  @override
  int get hashCode => Object.hash(id, x, w, h);
  @override
  String toString() => '$id@$x ${w}x$h';
}

/// Un rectángulo de la rejilla: un módulo ya colocado o un hueco.
class RackRect {
  final int x, y, w, h;
  const RackRect(this.x, this.y, this.w, this.h);
  int get right => x + w;
  int get bottom => y + h;
  bool overlaps(RackRect o) => x < o.right && o.x < right && y < o.bottom && o.y < bottom;

  @override
  bool operator ==(Object other) =>
      other is RackRect && other.x == x && other.y == y && other.w == w && other.h == h;
  @override
  int get hashCode => Object.hash(x, y, w, h);
  @override
  String toString() => '($x,$y ${w}x$h)';
}

enum RackStep { left, right, up, down }

/// Un panel: módulos en orden de montaje sobre [columns] columnas. Inmutable;
/// cada cambio devuelve otro panel, siempre válido, o null si no se puede.
class RackLayout {
  static const int maxSlots = 40;

  final int columns;
  final List<RackSlot> slots;

  RackLayout._(this.columns, List<RackSlot> slots) : slots = List.unmodifiable(slots);

  /// Ajusta cada módulo a los límites y quita los repetidos o desconocidos.
  factory RackLayout(int columns, Iterable<RackSlot> slots) {
    final seen = <String>{};
    return RackLayout._(columns, [
      for (final s in slots)
        if (RackSlot.pieceOf(s.id) != null && seen.length < maxSlots && seen.add(s.id)) _fit(s, columns),
    ]);
  }

  static int maxWidth(RackPiece piece, int columns) => math.min(kPieceSpecs[piece]!.maxW, columns);

  static RackSlot _fit(RackSlot s, int columns) {
    final spec = kPieceSpecs[s.piece]!;
    final w = s.w.clamp(spec.minW, maxWidth(s.piece, columns));
    return RackSlot(s.id, s.x.clamp(0, columns - w), w, s.h.clamp(spec.minH, spec.maxH));
  }

  /// Lee un panel guardado. null si no hay nada aprovechable (el que llama pone
  /// el de fábrica); los módulos dañados se saltan de uno en uno. Una lista vacía
  /// es un panel vacío a propósito.
  static RackLayout? decode(Object? stored, int columns) {
    if (stored is! List) return null;
    final slots = <RackSlot>[];
    for (final entry in stored) {
      if (entry is! Map) continue;
      final id = entry['i'], x = entry['x'], w = entry['w'], h = entry['h'];
      if (id is! String || x is! int || w is! int || h is! int || RackSlot.pieceOf(id) == null) continue;
      slots.add(RackSlot(id, x, w, h));
    }
    if (slots.isEmpty && stored.isNotEmpty) return null;
    return RackLayout(columns, slots);
  }

  List<Map<String, Object>> toJson() => [for (final s in slots) s.toJson()];

  bool contains(String id) => slots.any((s) => s.id == id);
  RackSlot? operator [](String id) {
    for (final s in slots) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Dónde cae cada módulo.
  late final Map<String, RackRect> rects = _place();

  Map<String, RackRect> _place() {
    final heights = List<int>.filled(columns, 0);
    final out = <String, RackRect>{};
    for (final s in slots) {
      var y = 0;
      for (var c = s.x; c < s.x + s.w; c++) {
        y = math.max(y, heights[c]);
      }
      for (var c = s.x; c < s.x + s.w; c++) {
        heights[c] = y + s.h;
      }
      out[s.id] = RackRect(s.x, y, s.w, s.h);
    }
    return out;
  }

  int get rows => rects.values.fold(0, (r, e) => math.max(r, e.bottom));

  /// Los huecos, en rectángulos lo más grandes posible, para taparlos.
  late final List<RackRect> blanks = _blanks();

  List<RackRect> _blanks() {
    final rows = this.rows;
    final busy = List.generate(rows, (_) => List<bool>.filled(columns, false));
    for (final r in rects.values) {
      for (var y = r.y; y < r.bottom; y++) {
        busy[y].fillRange(r.x, r.right, true);
      }
    }
    final out = <RackRect>[];
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < columns; x++) {
        if (busy[y][x]) continue;
        var w = 1;
        while (x + w < columns && !busy[y][x + w]) {
          w++;
        }
        var h = 1;
        while (y + h < rows && !busy[y + h].sublist(x, x + w).contains(true)) {
          h++;
        }
        for (var r = y; r < y + h; r++) {
          busy[r].fillRange(x, x + w, true);
        }
        out.add(RackRect(x, y, w, h));
      }
    }
    return out;
  }

  static bool _sameColumns(RackRect a, RackRect b) => a.x < b.right && b.x < a.right;
  static bool _sameRows(RackRect a, RackRect b) => a.y < b.bottom && b.y < a.bottom;

  /// Suelta [id] con su esquina en la columna [x] y a la altura [top] (puede ir
  /// entre dos filas). Si pisa al vecino de al lado, se cambian el sitio.
  RackLayout moveTo(String id, int x, double top) {
    final me = this[id];
    if (me == null) return this;
    final from = rects[id]!;
    final nx = x.clamp(0, columns - me.w);
    // Al bajar cuenta el borde inferior: así basta con asomarse a media altura
    // del siguiente para pasar por debajo.
    final edge = top >= from.y ? top + me.h : top;
    final target = RackRect(nx, from.y, me.w, me.h);
    final others = <(RackSlot, RackRect)>[];
    for (final s in slots) {
      if (s.id == id) continue;
      final r = rects[s.id]!;
      var slot = s;
      final beside = !_sameColumns(r, from) && _sameRows(r, from);
      if (nx != from.x && beside && (top - from.y).abs() < 1 && _sameColumns(r, target)) {
        final swapped = r.x > from.x ? r.x - me.w : r.x + me.w;
        if (swapped >= 0 && swapped + s.w <= columns) slot = s.copyWith(x: swapped);
      }
      others.add((slot, r));
    }
    bool before(RackRect r) => r.y + r.h / 2 < edge;
    return RackLayout._(columns, [
      for (final (s, r) in others)
        if (before(r)) s,
      me.copyWith(x: nx),
      for (final (s, r) in others)
        if (!before(r)) s,
    ]);
  }

  /// Un paso con las flechas; null si ya está en el borde.
  RackLayout? step(String id, RackStep direction) {
    final me = this[id];
    if (me == null) return null;
    final from = rects[id]!;
    if (direction == RackStep.left || direction == RackStep.right) {
      final right = direction == RackStep.right;
      final x = me.x + (right ? 1 : -1);
      if (x < 0 || x + me.w > columns) return null;
      final next = RackRect(x, from.y, me.w, me.h);
      for (final s in slots) {
        final r = rects[s.id]!;
        if (s.id == id || _sameColumns(r, from) || !next.overlaps(r)) continue;
        // Pegado a otro: se cruzan de un salto en vez de empujarlo abajo.
        final left = math.min(me.x, s.x);
        if (left + me.w + s.w > columns) break;
        return RackLayout._(columns, [
          for (final e in slots)
            if (e.id == id)
              e.copyWith(x: right ? left + s.w : left)
            else if (e.id == s.id)
              e.copyWith(x: right ? left : left + me.w)
            else
              e,
        ]);
      }
      return _replace(id, me.copyWith(x: x));
    }
    final up = direction == RackStep.up;
    RackSlot? neighbour;
    for (final s in slots) {
      final r = rects[s.id]!;
      if (s.id == id || !_sameColumns(r, from) || (up ? r.y >= from.y : r.y <= from.y)) continue;
      final best = neighbour == null ? null : rects[neighbour.id]!;
      if (best == null || (up ? r.y > best.y : r.y < best.y)) neighbour = s;
    }
    if (neighbour == null) return null;
    final rest = [for (final s in slots) if (s.id != id) s];
    rest.insert(rest.indexOf(neighbour) + (up ? 0 : 1), me);
    return RackLayout._(columns, rest);
  }

  RackLayout _replace(String id, RackSlot next) =>
      RackLayout._(columns, [for (final s in slots) s.id == id ? next : s]);

  /// Cambia el tamaño dentro de los límites de la pieza. null si no cambia nada.
  RackLayout? resize(String id, int w, int h) {
    final me = this[id];
    if (me == null) return null;
    final next = _fit(RackSlot(id, me.x, w, h), columns);
    return next == me ? null : _replace(id, next);
  }

  bool canResize(String id, {int dw = 0, int dh = 0}) {
    final me = this[id];
    return me != null && resize(id, me.w + dw, me.h + dh) != null;
  }

  RackLayout remove(String id) => RackLayout._(columns, [for (final s in slots) if (s.id != id) s]);

  /// Pone [other] en el sitio de [id], con su tamaño si le vale.
  RackLayout swap(String id, String other) {
    final me = this[id];
    if (me == null || RackSlot.pieceOf(other) == null || contains(other)) return this;
    return _replace(id, _fit(RackSlot(other, me.x, me.w, me.h), columns));
  }

  /// Monta una pieza nueva: en [blank] si se eligió un hueco, y si no, en la
  /// columna donde quede más arriba.
  RackLayout add(String id, {RackRect? blank}) {
    final piece = RackSlot.pieceOf(id);
    if (piece == null || contains(id) || slots.length >= maxSlots) return this;
    final spec = kPieceSpecs[piece]!;
    final fits = blank != null && blank.w >= spec.minW && blank.h >= spec.minH;
    if (fits) {
      final slot = _fit(RackSlot(id, blank.x, math.min(spec.defW, blank.w), math.min(spec.defH, blank.h)), columns);
      // Justo antes del primero que quede por debajo del hueco.
      var at = slots.length;
      for (var i = 0; i < slots.length; i++) {
        final r = rects[slots[i].id]!;
        if (r.y >= blank.bottom && _sameColumns(r, RackRect(slot.x, blank.y, slot.w, slot.h))) {
          at = i;
          break;
        }
      }
      return RackLayout._(columns, [...slots.sublist(0, at), slot, ...slots.sublist(at)]);
    }
    final base = _fit(RackSlot(id, 0, spec.defW, spec.defH), columns);
    var best = 0, bestY = 1 << 30;
    for (var x = 0; x + base.w <= columns; x++) {
      var y = 0;
      for (final r in rects.values) {
        if (r.x < x + base.w && x < r.right) y = math.max(y, r.bottom);
      }
      if (y < bestY) (best, bestY) = (x, y);
    }
    return RackLayout._(columns, [...slots, base.copyWith(x: best)]);
  }

  @override
  bool operator ==(Object other) {
    if (other is! RackLayout || other.columns != columns || other.slots.length != slots.length) return false;
    for (var i = 0; i < slots.length; i++) {
      if (slots[i] != other.slots[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(columns, Object.hashAll(slots));
}

/// Los cuatro paneles guardados.
enum RackBank { diario, letra, estudio, calma }

const int kPhoneColumns = 4;
const int kDesktopColumns = 8;

/// Clave de `SkinOptions` donde se guardan los paneles de [columns] columnas: el
/// del escritorio y el del teléfono son independientes.
String rackOptionKey(int columns) => 'rack$columns';

RackLayout factoryRack(RackBank bank, int columns) {
  RackSlot s(RackPiece p, int x, int w, int h) => RackSlot.of(p, x, w, h);
  const p = RackPiece.values;
  assert(p.length == kPieceSpecs.length);
  if (columns >= kDesktopColumns) {
    return RackLayout(columns, switch (bank) {
      RackBank.diario => [
          s(RackPiece.cover, 0, 4, 4),
          s(RackPiece.title, 4, 4, 1),
          s(RackPiece.wave, 4, 4, 1),
          s(RackPiece.transport, 4, 4, 1),
          s(RackPiece.switches, 4, 4, 1),
          s(RackPiece.lyrics, 0, 4, 6),
          s(RackPiece.queue, 4, 4, 6),
        ],
      RackBank.letra => [
          s(RackPiece.lyrics, 0, 5, 10),
          s(RackPiece.cover, 5, 3, 3),
          s(RackPiece.title, 5, 3, 2),
          s(RackPiece.wave, 5, 3, 2),
          s(RackPiece.transport, 5, 3, 2),
          s(RackPiece.volume, 5, 3, 1),
        ],
      RackBank.estudio => [
          s(RackPiece.dial, 0, 2, 4),
          s(RackPiece.cover, 2, 2, 2),
          s(RackPiece.wave, 4, 4, 2),
          s(RackPiece.title, 2, 2, 2),
          s(RackPiece.transport, 4, 4, 1),
          s(RackPiece.switches, 4, 4, 1),
          s(RackPiece.eq, 0, 4, 4),
          s(RackPiece.queue, 4, 4, 4),
          s(RackPiece.sleep, 0, 2, 1),
          s(RackPiece.speed, 2, 2, 1),
          s(RackPiece.volume, 4, 4, 1),
          s(RackPiece.week, 0, 4, 3),
          s(RackPiece.lyrics, 4, 4, 3),
          s(RackPiece.mixer, 0, 4, 1),
          s(RackPiece.link, 4, 4, 1),
        ],
      RackBank.calma => [
          s(RackPiece.cover, 0, 8, 7),
          s(RackPiece.title, 0, 8, 1),
          s(RackPiece.wave, 0, 8, 1),
          s(RackPiece.transport, 0, 8, 1),
        ],
    });
  }
  return RackLayout(columns, switch (bank) {
    RackBank.diario => [
        s(RackPiece.cover, 0, 3, 4),
        s(RackPiece.switches, 3, 1, 4),
        s(RackPiece.title, 0, 4, 1),
        s(RackPiece.wave, 0, 4, 2),
        s(RackPiece.transport, 0, 4, 2),
        s(RackPiece.lyrics, 0, 4, 1),
      ],
    RackBank.letra => [
        s(RackPiece.lyrics, 0, 4, 7),
        s(RackPiece.cover, 0, 2, 2),
        s(RackPiece.title, 2, 2, 2),
        s(RackPiece.wave, 0, 4, 1),
        s(RackPiece.transport, 0, 4, 1),
      ],
    RackBank.estudio => [
        s(RackPiece.dial, 0, 2, 4),
        s(RackPiece.cover, 2, 2, 3),
        s(RackPiece.title, 2, 2, 1),
        s(RackPiece.transport, 0, 4, 1),
        s(RackPiece.eq, 0, 4, 4),
        s(RackPiece.switches, 0, 4, 1),
        s(RackPiece.sleep, 0, 2, 1),
        s(RackPiece.speed, 2, 2, 1),
        s(RackPiece.queue, 0, 4, 4),
        s(RackPiece.mixer, 0, 4, 1),
        s(RackPiece.link, 0, 4, 1),
      ],
    RackBank.calma => [
        s(RackPiece.cover, 0, 4, 5),
        s(RackPiece.title, 0, 4, 1),
        s(RackPiece.wave, 0, 4, 1),
        s(RackPiece.transport, 0, 4, 2),
      ],
  });
}

/// El panel guardado en [stored] (el objeto de [rackOptionKey]) o el de fábrica.
RackLayout rackFor(Map<String, Object?> stored, RackBank bank, int columns) =>
    RackLayout.decode(stored[bank.name], columns) ?? factoryRack(bank, columns);
