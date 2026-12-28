import '../models/song.dart';

/// Copia de [songs] en el orden elegido en la playlist ('manual', 'artist',
/// 'title' o 'duration'), sin las de [excludedIds]. Los empates conservan el
/// orden de la playlist: `List.sort` no es estable y la cola podría no
/// coincidir con lo que se ve.
List<Song> orderedPlaylistSongs(
  List<Song> songs,
  String sortBy, {
  Iterable<String> excludedIds = const [],
}) {
  final excluded = excludedIds.toSet();
  final indexed = [for (final s in songs) if (!excluded.contains(s.id)) s].indexed.toList();
  final int Function(Song a, Song b)? compare = switch (sortBy) {
    'artist' => (a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
    'title' => (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    'duration' => (a, b) => a.duration.compareTo(b.duration),
    _ => null,
  };
  if (compare != null) {
    indexed.sort((a, b) {
      final order = compare(a.$2, b.$2);
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
  }
  return [for (final (_, song) in indexed) song];
}

/// Orden completo de la playlist tras mover una canción de [visible] (índices ya
/// ajustados). Con una búsqueda activa sólo se ven algunas: las demás conservan
/// su sitio y las visibles se reparten los huecos que ya ocupaban.
List<String> reorderedPlaylistIds(List<Song> all, List<Song> visible, int from, int to) {
  final moved = [for (final s in visible) s.id];
  moved.insert(to, moved.removeAt(from));
  final shown = moved.toSet();
  final next = moved.iterator;
  return [
    for (final song in all)
      if (!shown.contains(song.id)) song.id else (next..moveNext()).current,
  ];
}

/// [query] llega ya en minúsculas y sin espacios en los bordes.
List<Song> filterSongsByQuery(List<Song> songs, String query) => songs
    .where((s) => s.title.toLowerCase().contains(query) || s.artist.toLowerCase().contains(query))
    .toList();

/// Cola y posición al tocar [tapped]: siempre la playlist entera ya ordenada,
/// también cuando se tocó un resultado de búsqueda. Si ya no está en ella (se
/// quitó mientras tanto), suena sola.
(List<Song>, int) playlistQueueFor(List<Song> ordered, Song tapped) {
  final index = ordered.indexWhere((s) => s.id == tapped.id);
  return index == -1 ? ([tapped], 0) : (List.of(ordered), index);
}

/// Dónde empezar, contando sólo las canciones reproducibles de [ids]
/// ([playable] va en paralelo): la pedida o, si su archivo no está disponible,
/// la siguiente que sí (dando la vuelta al llegar al final).
int playableStartIndex(List<String> ids, List<bool> playable, String targetId) {
  final target = ids.indexOf(targetId);
  if (target == -1) return 0;
  final before = playable.take(target).where((ok) => ok).length;
  return playable.skip(target).any((ok) => ok) ? before : 0;
}
