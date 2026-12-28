import 'dart:math';

/// Lógica pura del aleatorio. El handler lo hace en todas las plataformas
/// reordenando la cola real (mpv no aplica `shuffleIndices` de just_audio y el
/// orden oculto de ExoPlayer se generaba una sola vez y no coincidía con la
/// cola visible), y deja que siguiente/anterior/auto-avance sigan siendo
/// lineales.

/// Copia de [items] con el elemento de [currentIndex] primero y el resto
/// barajado. Con un índice fuera de rango se baraja todo.
List<T> shuffleKeepingCurrent<T>(List<T> items, int currentIndex, Random random) {
  final hasCurrent = currentIndex >= 0 && currentIndex < items.length;
  final rest = <T>[
    for (var i = 0; i < items.length; i++)
      if (!hasCurrent || i != currentIndex) items[i],
  ]..shuffle(random);
  return hasCurrent ? [items[currentIndex], ...rest] : rest;
}

/// Orden original de [original] restringido a lo que sigue en [current], y al
/// final lo añadido mientras estaba barajado (en el orden de [current]).
List<T> restoreOriginalOrder<T>(
  List<T> current,
  List<T> original,
  String Function(T) key,
) {
  final present = {for (final item in current) key(item)};
  final seen = <String>{};
  final out = <T>[];
  for (final item in original) {
    final k = key(item);
    if (present.contains(k) && seen.add(k)) out.add(item);
  }
  for (final item in current) {
    if (seen.add(key(item))) out.add(item);
  }
  return out;
}

/// Orden de la ronda siguiente en repetir-todo: baraja toda la cola y evita
/// que abra la canción que acaba de sonar ([lastKey]), para que el cierre de
/// una vuelta no se repita como apertura de la siguiente.
List<T> nextRoundOrder<T>(
  List<T> items,
  String lastKey,
  String Function(T) key,
  Random random,
) {
  final out = List<T>.of(items)..shuffle(random);
  if (out.length < 2 || key(out.first) != lastKey) return out;
  final swappable = [
    for (var i = 1; i < out.length; i++)
      if (key(out[i]) != lastKey) i,
  ];
  if (swappable.isEmpty) return out;
  final j = swappable[random.nextInt(swappable.length)];
  final first = out[0];
  out[0] = out[j];
  out[j] = first;
  return out;
}

/// Cola lista para cuando empiece la última canción de la vuelta: ella sigue
/// al final y todo lo anterior se rebaraja. En repetir-todo el wrap lo hace el
/// reproductor por su cuenta (ExoPlayer y mpv saltan solos al índice 0), así
/// que el orden de la ronda siguiente tiene que estar ya puesto antes.
List<T> nextRoundKeepingLast<T>(
  List<T> items,
  String Function(T) key,
  Random random,
) {
  if (items.length < 3) return List<T>.of(items);
  final last = items.last;
  final lastKey = key(last);
  final round = nextRoundOrder(items, lastKey, key, random);
  return [
    for (final item in round)
      if (key(item) != lastKey) item,
    last,
  ];
}

/// [items] ordenados según [savedIds]: los ids ausentes de [items] se ignoran
/// y lo que [savedIds] no menciona va al final en su orden original. Un id
/// repetido en [items] consume una aparición guardada por elemento.
List<T> orderBySavedIds<T>(
  List<T> items,
  List<String> savedIds,
  String Function(T) key,
) {
  final pending = <String, List<int>>{};
  for (var i = 0; i < items.length; i++) {
    pending.putIfAbsent(key(items[i]), () => <int>[]).add(i);
  }
  final used = List<bool>.filled(items.length, false);
  final out = <T>[];
  for (final id in savedIds) {
    final bucket = pending[id];
    if (bucket == null || bucket.isEmpty) continue;
    final i = bucket.removeAt(0);
    used[i] = true;
    out.add(items[i]);
  }
  for (var i = 0; i < items.length; i++) {
    if (!used[i]) out.add(items[i]);
  }
  return out;
}

/// Cola y orden original a restaurar tras reiniciar. [candidates] son las
/// canciones disponibles (orden de la base de datos); la cola sale en el orden
/// guardado ([queueIds]) y no se rebaraja. Con el aleatorio activo, el orden
/// original sale de [originalIds]; sin él (estado de una versión anterior) la
/// cola restaurada pasa a ser la base. Con el aleatorio apagado no hay original.
({List<T> queue, List<T>? original}) restoreQueueOrders<T>(
  List<T> candidates,
  List<String> queueIds,
  List<String>? originalIds,
  bool shuffleOn,
  String Function(T) key,
) {
  final wanted = queueIds.toSet();
  final queue = orderBySavedIds(
    [for (final c in candidates) if (wanted.contains(key(c))) c],
    queueIds,
    key,
  );
  if (!shuffleOn) return (queue: queue, original: null);
  final original = originalIds == null ? List<T>.of(queue) : orderBySavedIds(queue, originalIds, key);
  return (queue: queue, original: original);
}

/// Mismos ids y en el mismo orden.
bool sameQueueIds(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
