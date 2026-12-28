/// Lógica pura del ordenamiento de la biblioteca: decide qué canciones van a
/// qué carpeta de playlist. No toca disco ni base de datos; el ejecutor
/// (`LibraryTidyService`) le pasa lo que ya listó y aplica el resultado.
///
/// Reglas (CLAUDE.md, "Local library"):
/// - un solo archivo físico por canción: si ya está dentro de la carpeta de
///   *cualquiera* de sus playlists, no se mueve;
/// - si no, va a la carpeta de su playlist preferida (la que eligió el
///   usuario al asignarla) o, sin preferencia, a la de su playlist más
///   antigua (fecha de creación, desempate por id);
/// - nunca se mueve: una canción protegida (en reproducción), `missing`, sin
///   `uri`, sin playlist local (bandeja o sólo online) ni una que el listado
///   no encontró.
library;

class TidyPlaylist {
  final String id;
  final String name;
  final DateTime creationDate;
  final bool isOnline;

  const TidyPlaylist({
    required this.id,
    required this.name,
    required this.creationDate,
    required this.isOnline,
  });
}

class TidySong {
  final String id;
  final String? uri;
  final bool missing;

  const TidySong({required this.id, required this.uri, required this.missing});
}

/// Dónde está hoy un archivo, según el listado de la biblioteca.
class TidyLocation {
  final String fileUri;
  final String fileName;
  final String parentUri;
  final String parentName;
  final bool parentIsRoot;

  const TidyLocation({
    required this.fileUri,
    required this.fileName,
    required this.parentUri,
    required this.parentName,
    required this.parentIsRoot,
  });
}

class TidyMove {
  final String songId;
  final String fromUri;
  final String fileName;
  final String fromParentUri;
  final String toPlaylistId;
  final String toFolderName;

  const TidyMove({
    required this.songId,
    required this.fromUri,
    required this.fileName,
    required this.fromParentUri,
    required this.toPlaylistId,
    required this.toFolderName,
  });
}

enum TidySkip { playing, missing, noUri, noPlaylist, notFound, alreadyPlaced }

class TidyPlan {
  final List<TidyMove> moves;
  final Map<TidySkip, int> skipped;

  const TidyPlan(this.moves, this.skipped);
}

/// [locationByUri] es el listado de la biblioteca (uri del archivo -> dónde
/// está). [folderNameFor] convierte el nombre de una playlist en el de su
/// carpeta (`StorageService.sanitizeFolderName`).
TidyPlan planLibraryTidy({
  required List<TidySong> songs,
  required List<TidyPlaylist> playlists,
  required Map<String, List<String>> playlistIdsBySong,
  required Map<String, TidyLocation> locationByUri,
  required String Function(String name) folderNameFor,
  required Set<String> protectedSongIds,
  Map<String, String> preferredHome = const {},
  Set<String>? onlySongIds,
}) {
  final localById = {
    for (final p in playlists)
      if (!p.isOnline) p.id: p,
  };
  final moves = <TidyMove>[];
  final skipped = <TidySkip, int>{};
  void skip(TidySkip reason) => skipped[reason] = (skipped[reason] ?? 0) + 1;

  for (final song in songs) {
    if (onlySongIds != null && !onlySongIds.contains(song.id)) continue;
    if (protectedSongIds.contains(song.id)) {
      skip(TidySkip.playing);
      continue;
    }
    if (song.missing) {
      skip(TidySkip.missing);
      continue;
    }
    final uri = song.uri;
    if (uri == null || uri.isEmpty) {
      skip(TidySkip.noUri);
      continue;
    }
    final memberships = [
      for (final id in playlistIdsBySong[song.id] ?? const <String>[])
        if (localById.containsKey(id)) localById[id]!,
    ];
    if (memberships.isEmpty) {
      skip(TidySkip.noPlaylist);
      continue;
    }
    final location = locationByUri[uri];
    if (location == null) {
      skip(TidySkip.notFound);
      continue;
    }
    if (!location.parentIsRoot &&
        memberships.any((p) => _isFolderOf(p, location.parentName, folderNameFor))) {
      skip(TidySkip.alreadyPlaced);
      continue;
    }

    final preferredId = preferredHome[song.id];
    final preferred = memberships.where((p) => p.id == preferredId);
    final home = preferred.isNotEmpty ? preferred.first : _oldest(memberships);
    moves.add(TidyMove(
      songId: song.id,
      fromUri: uri,
      fileName: location.fileName,
      fromParentUri: location.parentUri,
      toPlaylistId: home.id,
      toFolderName: folderNameFor(home.name),
    ));
  }
  return TidyPlan(moves, skipped);
}

bool _isFolderOf(
  TidyPlaylist playlist,
  String folderName,
  String Function(String) folderNameFor,
) =>
    folderName == playlist.name || folderName == folderNameFor(playlist.name);

TidyPlaylist _oldest(List<TidyPlaylist> playlists) {
  final sorted = [...playlists]..sort((a, b) {
      final byDate = a.creationDate.compareTo(b.creationDate);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
  return sorted.first;
}
