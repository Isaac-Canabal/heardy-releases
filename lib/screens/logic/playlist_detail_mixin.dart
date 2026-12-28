import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import '../../providers/download_provider.dart';
import '../../providers/music_provider.dart';
import '../../services/audio_player_handler.dart';
import '../../services/download_source.dart';
import '../../models/playlist.dart';
import '../../models/song.dart';
import '../../widgets/desktop_shell_scope.dart';
import '../../widgets/playlist_target_sheet.dart';
import '../../widgets/rematch_review_sheet.dart';
import '../../services/rematch_service.dart';
import '../heardy_mixer_screen.dart';
import '../../theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../playlist_detail_screen.dart' show missingPlaylistEntries;
import '../../widgets/max_width_center.dart';
import '../../services/friendly_error.dart';
import '../../services/playlist_queue_logic.dart';
import '../../theme/app_colors.dart';

/// El detalle de una playlist del dispositivo sin su aspecto: carga, busca,
/// ordena, reproduce, mueve, quita con deshacer, actualiza desde el origen y
/// vuelve a buscar. Las canciones se leen de `MusicProvider.currentPlaylistSongs`.
mixin PlaylistDetailMixin<W extends StatefulWidget> on State<W> {
  String get playlistId;

  final TextEditingController songSearchController = TextEditingController();
  final TextEditingController renameController = TextEditingController();
  String songQuery = '';
  String sortBy = 'manual'; // manual, artist, title, date
  bool isReordering = false;
  bool isUpdatingFromYoutube = false;
  bool rematchMode = false;
  final Set<String> rematchSelected = {};
  final List<String> temporarilyRemovedSongIds = [];

  @override
  void initState() {
    super.initState();
    // Load playlist tracks when screen mounts
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<MusicProvider>(context, listen: false);
      final isOnline = provider.playlists.any((p) => p.id == playlistId && p.isOnline);
      if (!isOnline) provider.loadSongsForPlaylist(playlistId);
    });
    songSearchController.addListener(() {
      setState(() {
        songQuery = songSearchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    songSearchController.dispose();
    renameController.dispose();
    super.dispose();
  }

  /// Expande de nuevo la playlist de origen y encola sólo lo que falta,
  /// comparando por `song.sourceUrl` — nunca vuelve a descargar lo que ya
  /// está. Sólo aparece para playlists con `originalUrl` (creadas desde una
  /// URL de YouTube en ImportScreen).
  Future<void> updateFromYoutube(Playlist playlist) async {
    final originalUrl = playlist.originalUrl;
    if (originalUrl == null || originalUrl.isEmpty || isUpdatingFromYoutube) return;

    setState(() => isUpdatingFromYoutube = true);
    try {
      final musicProvider = context.read<MusicProvider>();
      final downloadProvider = context.read<DownloadProvider>();
      final source = context.read<DownloadSource>();

      final remote = await source.resolvePlaylist(originalUrl);
      final missing = missingPlaylistEntries(remote, musicProvider.currentPlaylistSongs);

      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      if (missing.isEmpty) {
        showPlaylistSnack(l10n.playlistNoNewSongs);
        return;
      }

      final added = await downloadProvider.enqueuePlaylist(
        RemotePlaylist(id: remote.id, name: remote.name, sourceUrl: remote.sourceUrl, entries: missing),
        playlistId: playlist.id,
      );
      downloadProvider.processQueue();
      if (!mounted) return;
      showPlaylistSnack(l10n.playlistSongsQueuedSnack(added));
    } on DownloadSourceException catch (e) {
      if (!mounted) return;
      showPlaylistSnack(localizedErrorReport(AppLocalizations.of(context)!, e), isError: true);
    } catch (e) {
      if (!mounted) return;
      showPlaylistSnack(AppLocalizations.of(context)!.playlistUpdateError(localizedErrorReport(AppLocalizations.of(context)!, e)), isError: true);
    } finally {
      if (mounted) setState(() => isUpdatingFromYoutube = false);
    }
  }

  void exitRematchMode() => setState(() {
        rematchMode = false;
        rematchSelected.clear();
      });

  /// Rebusca las canciones marcadas (título limpio, sin el vídeo actual), deja
  /// revisar las propuestas y sólo entonces encola las descargas nuevas.
  Future<void> runRematch(List<Song> playlistSongs) async {
    final selected = playlistSongs.where((s) => rematchSelected.contains(s.id)).toList();
    if (selected.isEmpty) return;
    final source = context.read<DownloadSource>();
    final downloads = context.read<DownloadProvider>();
    final l10n = AppLocalizations.of(context)!;

    var cancelled = false;
    final done = ValueNotifier<int>(0);
    final navigator = Navigator.of(context, rootNavigator: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.sheet,
        content: ValueListenableBuilder<int>(
          valueListenable: done,
          builder: (_, value, __) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.rematchProgress(value, selected.length), style: TextStyle(color: AppColors.onSurface)),
              const SizedBox(height: 12),
              LinearProgressIndicator(value: selected.isEmpty ? null : value / selected.length),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const Key('rematch_progress_cancel'),
            onPressed: () => cancelled = true,
            child: Text(l10n.commonCancel),
          ),
        ],
      ),
    );

    List<RematchResult>? results;
    Object? error;
    try {
      results = await rematchSongs(
        [
          for (final s in selected)
            RematchSong(id: s.id, title: s.title, artist: s.artist, durationSeconds: s.duration, sourceUrl: s.sourceUrl),
        ],
        source,
        isCancelled: () => cancelled,
        onProgress: (d, _) => done.value = d,
      );
    } catch (e) {
      error = e;
    } finally {
      if (navigator.canPop()) navigator.pop();
      done.dispose();
    }
    if (!mounted) return;

    if (error != null) {
      showPlaylistSnack(l10n.rematchError(localizedErrorReport(l10n, error)), isError: true);
      return;
    }
    if (cancelled || results == null || results.isEmpty) return;

    final replacements = await showRematchReviewSheet(context, results);
    if (replacements == null || replacements.isEmpty || !mounted) return;

    final outcome = await queueRematchReplacements(downloads, playlistId, replacements, playlistSongs);
    downloads.processQueue();
    if (!mounted) return;
    exitRematchMode();
    showPlaylistSnack(
      l10n.rematchQueuedSnack(outcome.queued) + (outcome.skipped > 0 ? ' ${l10n.rematchAlreadyThere(outcome.skipped)}' : ''),
    );
  }

  void showPlaylistSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.withValues(alpha: 0.8) : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Map entire playlist items to MediaItem instances, load the queue, and play target song.
  Future<void> playSong(AudioPlayerHandler audioHandler, List<Song> songs, Song targetSong, String playlistName) async {
    DesktopShellScope.maybeOf(context)?.openNowPlaying();
    final (queueSongs, startIndex) = playlistQueueFor(songs, targetSong);
    final List<MediaItem> mediaItems = queueSongs.map((song) {
      return MediaItem(
        id: song.id,
        album: playlistName,
        title: song.title,
        artist: song.artist,
        duration: Duration(seconds: song.duration),
        artUri: song.artPath.isNotEmpty ? Uri.file(song.artPath) : null,
        extras: {
          'filePath': song.playablePath,
          'artPath': song.artPath,
          'playlist_id': playlistId,
        },
      );
    }).toList();

    await audioHandler.playPlaylist(mediaItems, mediaItems[startIndex].id);
  }

  Future<void> showSongActions(
    BuildContext context,
    AudioPlayerHandler audioHandler,
    MusicProvider musicProvider,
    Song song,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(kScreenGutter, 20, kScreenGutter, 8),
              child: Text(
                song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.onSurface, fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: Icon(Icons.drive_file_move_outline, color: AppColors.ink70),
              title: Text(l10n.playlistMoveToOther, style: TextStyle(color: AppColors.onSurface)),
              onTap: () => Navigator.pop(sheetContext, 'move'),
            ),
            ListTile(
              leading: Icon(Icons.content_copy_rounded, color: AppColors.ink70),
              title: Text(l10n.playlistCopyToOther, style: TextStyle(color: AppColors.onSurface)),
              onTap: () => Navigator.pop(sheetContext, 'copy'),
            ),
            ListTile(
              leading: Icon(Icons.swap_vert_rounded, color: AppColors.ink70),
              title: Text(l10n.playlistChangePosition, style: TextStyle(color: AppColors.onSurface)),
              onTap: () => Navigator.pop(sheetContext, 'position'),
            ),
            ListTile(
              key: const Key('song_action_mix'),
              leading: Icon(Icons.multitrack_audio_rounded, color: AppColors.ink70),
              title: Text(l10n.mixerMixWith, style: TextStyle(color: AppColors.onSurface)),
              onTap: () => Navigator.pop(sheetContext, 'mix'),
            ),
            ListTile(
              key: const Key('song_action_rematch'),
              leading: Icon(Icons.manage_search_rounded, color: AppColors.ink70),
              title: Text(l10n.rematchTooltip, style: TextStyle(color: AppColors.onSurface)),
              onTap: () => Navigator.pop(sheetContext, 'rematch'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (action == null || !mounted) return;

    switch (action) {
      case 'move':
        final choice = await pickTargetPlaylist(
          context,
          excludePlaylistId: playlistId,
          kind: Playlist.kindLocal,
        );
        if (choice == null || !mounted) return;
        final targetId = await resolveTargetPlaylistId(context, choice);
        if (targetId == null || !mounted) return;
        await musicProvider.moveSongToPlaylist(song.id, playlistId, targetId);
        if (musicProvider.currentPlaylistId == playlistId) {
          await musicProvider.refreshAudioHandlerQueue(audioHandler);
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.playlistMovedSnack(song.title)),
            ),
          );
        }
        break;
      case 'copy':
        final choice = await pickTargetPlaylist(
          context,
          excludePlaylistId: playlistId,
          kind: Playlist.kindLocal,
        );
        if (choice == null || !mounted) return;
        final targetId = await resolveTargetPlaylistId(context, choice);
        if (targetId == null || !mounted) return;
        await musicProvider.copySongToPlaylist(song.id, targetId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.playlistCopiedSnack(song.title)),
            ),
          );
        }
        break;
      case 'position':
        final total = musicProvider.currentPlaylistSongs.length;
        if (total == 0) return;
        final position = await promptPosition(context, total);
        if (position == null || !mounted) return;
        final orderedIds = musicProvider.currentPlaylistSongs.map((s) => s.id).toList();
        final currentIndex = orderedIds.indexOf(song.id);
        if (currentIndex == -1) return;
        orderedIds.removeAt(currentIndex);
        orderedIds.insert((position - 1).clamp(0, orderedIds.length), song.id);
        setState(() {
          sortBy = 'manual';
        });
        await musicProvider.reorderSongsInPlaylist(playlistId, orderedIds);
        break;
      case 'mix':
        await Navigator.of(context).push(HeardyMixerScreen.route(preselectA: song));
        break;
      case 'rematch':
        rematchSelected
          ..clear()
          ..add(song.id);
        await runRematch(musicProvider.currentPlaylistSongs);
        rematchSelected.clear();
        break;
    }
  }

  Future<int?> promptPosition(BuildContext context, int total) {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    return showDialog<int>(
      context: context,
      builder: (dialogContext) {
        String? errorText;
        return StatefulBuilder(
          builder: (dialogContext, setState) {
            return AlertDialog(
              backgroundColor: AppColors.sheet,
              title: Text(l10n.playlistNewPositionTitle, style: TextStyle(color: AppColors.onSurface)),
              content: TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                autofocus: true,
                style: TextStyle(color: AppColors.onSurface),
                decoration: InputDecoration(
                  hintText: l10n.playlistPositionHint(total),
                  hintStyle: TextStyle(color: AppColors.ink38),
                  errorText: errorText,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(l10n.commonCancel),
                ),
                TextButton(
                  onPressed: () {
                    final value = int.tryParse(controller.text.trim());
                    if (value == null || value < 1 || value > total) {
                      setState(() {
                        errorText = l10n.playlistPositionError(total);
                      });
                      return;
                    }
                    Navigator.of(dialogContext).pop(value);
                  },
                  child: Text(l10n.commonAccept),
                ),
              ],
            );
          },
        );
      },
    );
  }


  /// Las canciones en el orden elegido, sin las que se están quitando. Es
  /// también la cola: la búsqueda filtra lo que se ve, no lo que suena.
  List<Song> orderedSongs(List<Song> all) =>
      orderedPlaylistSongs(all, sortBy, excludedIds: temporarilyRemovedSongIds);

  Future<void> playNext(Song song, String playlistName) async {
    final l10n = AppLocalizations.of(context)!;
    final item = MediaItem(
      id: song.id,
      album: playlistName,
      title: song.title,
      artist: song.artist,
      duration: Duration(seconds: song.duration),
      artUri: song.artPath.isNotEmpty ? Uri.file(song.artPath) : null,
      extras: {
        'filePath': song.playablePath,
        'artPath': song.artPath,
        'playlist_id': playlistId,
      },
    );
    await context.read<AudioPlayerHandler>().insertPlayNext(item);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(l10n.playlistPlayNextSnack(song.title)),
        duration: const Duration(seconds: 2),
      ));
  }

  /// La quita de la vista al momento y de la playlist cuando pasa el aviso con
  /// «Deshacer».
  Future<void> removeSongWithUndo(Song song) async {
    final l10n = AppLocalizations.of(context)!;
    final music = context.read<MusicProvider>();
    final handler = context.read<AudioPlayerHandler>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => temporarilyRemovedSongIds.add(song.id));
    var undone = false;
    messenger.clearSnackBars();
    await messenger
        .showSnackBar(SnackBar(
          content: Text(l10n.playlistDeletedSnack(song.title)),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: l10n.playlistUndo,
            textColor: AppColors.caution,
            onPressed: () {
              undone = true;
              messenger.hideCurrentSnackBar();
              if (mounted) setState(() => temporarilyRemovedSongIds.remove(song.id));
            },
          ),
        ))
        .closed;
    if (!undone) {
      await music.removeSongFromPlaylist(playlistId, song.id);
      if (music.currentPlaylistId == playlistId) await music.refreshAudioHandlerQueue(handler);
    }
    temporarilyRemovedSongIds.remove(song.id);
  }

  /// [visible] son las canciones en pantalla; los índices, los que da
  /// `ReorderableListView`.
  Future<void> reorderVisible(List<Song> visible, int oldIndex, int newIndex) {
    if (oldIndex < newIndex) newIndex -= 1;
    final music = context.read<MusicProvider>();
    final all = orderedPlaylistSongs(music.currentPlaylistSongs, sortBy);
    final ids = reorderedPlaylistIds(all, visible, oldIndex, newIndex);
    // La lista en pantalla se mueve ya, sin esperar a la base de datos.
    visible.insert(newIndex, visible.removeAt(oldIndex));
    return music.reorderSongsInPlaylist(playlistId, ids);
  }
}
