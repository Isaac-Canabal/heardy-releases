import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/playlist.dart';
import '../../providers/music_provider.dart';
import '../../services/database_helper.dart';
import 'bastidor_strings.dart';
import 'rack_gauges.dart';

/// Lo que una carpeta enseña por fuera.
class FolderContents {
  final List<Spine> spines;
  final int totalSeconds;
  const FolderContents(this.spines, this.totalSeconds);

  static Future<FolderContents> load(Playlist playlist) async {
    final db = DatabaseHelper.instance;
    final spines = playlist.isOnline
        ? [
            for (final t in await db.getRemoteTracksForPlaylist(playlist.id))
              Spine(id: t.videoId, title: t.title, seconds: t.durationSeconds ?? 0, coverUrl: t.thumbnailUrl),
          ]
        : [
            for (final s in await db.getSongsForPlaylist(playlist.id))
              Spine(id: s.id, title: s.title, seconds: s.duration, coverPath: s.artPath),
          ];
    return FolderContents(spines, spines.fold(0, (t, s) => t + s.seconds));
  }
}

String songsLabel(BuildContext context, int count) => switch (count) {
      0 => BastidorStrings.noSongs.of(context),
      1 => BastidorStrings.oneSong.of(context),
      _ => BastidorStrings.songs.of(context, {'n': count}),
    };

/// Carga una carpeta y la vuelve a cargar cuando cambia la biblioteca. Mientras
/// tanto entrega lo último que supo (null la primera vez).
class FolderBuilder extends StatefulWidget {
  final Playlist playlist;
  final Widget Function(BuildContext context, FolderContents? contents) builder;
  const FolderBuilder({super.key, required this.playlist, required this.builder});

  @override
  State<FolderBuilder> createState() => _FolderBuilderState();
}

class _FolderBuilderState extends State<FolderBuilder> {
  FolderContents? _contents;
  Object? _revision;
  int _generation = 0;

  Future<void> _load() async {
    final generation = ++_generation;
    try {
      final contents = await FolderContents.load(widget.playlist);
      if (mounted && generation == _generation) setState(() => _contents = contents);
    } catch (e) {
      debugPrint('Bastidor: no se pudo leer una carpeta (${e.runtimeType})');
    }
  }

  @override
  Widget build(BuildContext context) {
    // La lista de playlists se rehace con cada cambio de su contenido.
    final revision = context.select<MusicProvider, Object>(
        (m) => (identityHashCode(m.playlists), m.librarySongsVersion, widget.playlist.id));
    if (revision != _revision) {
      _revision = revision;
      _load();
    }
    return widget.builder(context, _contents);
  }
}
