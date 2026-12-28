import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/playlist.dart';
import '../providers/music_provider.dart';
import '../screens/friends_screen.dart';
import '../screens/online_playlist_detail_screen.dart';
import '../services/audio_player_handler.dart';
import '../services/friendly_error.dart';
import '../services/stream_resolver.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'desktop_shell_scope.dart';
import 'playlist_kind_picker.dart';
import 'username_claim_sheet.dart';

// Lo que se puede hacer con una playlist desde Inicio, para que cada tema sólo
// ponga los botones. El resumen (canciones, duración, carátula) sale de
// `DatabaseHelper.instance.getPlaylistSummary`.

/// Reproduce una playlist entera, del dispositivo u online.
void playWholePlaylist(BuildContext context, Playlist playlist) {
  if (playlist.isOnline) {
    playOnlinePlaylistWithFeedback(context, playlist.id);
    return;
  }
  DesktopShellScope.maybeOf(context)?.openNowPlaying();
  context.read<MusicProvider>().playPlaylistFromStart(playlist.id, context.read<AudioPlayerHandler>());
}

/// Pide nombre y tipo, y la crea.
Future<void> createPlaylistFlow(BuildContext context) async {
  final provider = context.read<MusicProvider>();
  final result = await showCreatePlaylistDialog(context, streamingAvailable: streamingSupported);
  if (result == null || !context.mounted) return;
  try {
    await provider.createPlaylist(result.name, kind: result.kind);
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(localizedErrorReport(AppLocalizations.of(context)!, e))),
    );
  }
}

void showRenamePlaylist(BuildContext context, Playlist playlist) {
  final l10n = AppLocalizations.of(context)!;
  final controller = TextEditingController(text: playlist.name);
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppTheme.surface,
      title: Text(l10n.commonRename, style: TextStyle(color: AppColors.onSurface)),
      content: TextField(
        controller: controller,
        style: TextStyle(color: AppColors.onSurface),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          onPressed: () {
            final name = controller.text.trim();
            if (name.isNotEmpty) {
              Provider.of<MusicProvider>(context, listen: false)
                  .renamePlaylist(playlist.id, name);
            }
            Navigator.pop(ctx);
          },
          child: Text(l10n.commonSave),
        ),
      ],
    ),
  );
}

/// Pregunta y, si se confirma, la borra.
Future<void> confirmDeletePlaylist(BuildContext context, Playlist playlist) async {
  final l10n = AppLocalizations.of(context)!;
  final music = context.read<MusicProvider>();
  final confirm = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppTheme.surface,
      title: Text(l10n.homeDeleteListTitle, style: TextStyle(color: AppColors.onSurface)),
      content: Text(
        playlist.isOnline ? l10n.onlinePlaylistDeleteBody(playlist.name) : l10n.homeDeleteListBody(playlist.name),
        style: TextStyle(color: AppColors.ink70),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.commonCancel)),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l10n.commonDelete, style: TextStyle(color: AppColors.danger)),
        ),
      ],
    ),
  );
  if (confirm != true) return;
  await music.deletePlaylist(playlist.id);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.homeDeletedSnack(playlist.name))));
}

/// Amigos es uno de los dos únicos sitios donde se pide el nombre de usuario
/// (el otro es compartir estadísticas).
Future<void> openFriends(BuildContext context) async {
  final username = await ensureUsername(context);
  if (username == null || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FriendsScreen()));
}
