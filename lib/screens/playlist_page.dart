import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/music_provider.dart';
import '../skins/skin_slot.dart';
import 'playlist_detail_screen.dart';

/// El detalle de una playlist, dibujado por el tema activo.
class PlaylistPage extends StatelessWidget {
  final String playlistId;
  const PlaylistPage({super.key, required this.playlistId});

  @override
  Widget build(BuildContext context) {
    final online = context.select<MusicProvider, bool>(
      (m) => m.playlists.any((p) => p.id == playlistId && p.isOnline),
    );
    return SkinSlot(
      skinned: (context, skin) =>
          online ? skin.onlinePlaylist(context, playlistId) : skin.playlist(context, playlistId),
      original: (_) => PlaylistDetailScreen(playlistId: playlistId),
    );
  }
}

Route<void> playlistRoute(String playlistId) =>
    MaterialPageRoute<void>(builder: (_) => PlaylistPage(playlistId: playlistId));
