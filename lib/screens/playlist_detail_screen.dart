import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import '../providers/music_provider.dart';
import '../services/audio_player_handler.dart';
import '../services/download_source.dart';
import '../models/song.dart';
import '../widgets/song_tile.dart';
import '../widgets/mini_player.dart';
import '../widgets/rematch_review_sheet.dart';
import '../widgets/transition_playlist_entry.dart';
import 'online_playlist_detail_screen.dart';
import '../theme/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../widgets/max_width_center.dart';
import '../services/playlist_queue_logic.dart';
import '../theme/app_colors.dart';
import 'logic/playlist_detail_mixin.dart';

/// Entradas de [remote] cuyo `sourceUrl` todavía no está entre las canciones
/// ya presentes en la playlist ([existingSongs]) — lo que decide qué se
/// vuelve a encolar al "Actualizar desde YouTube" sin descargar dos veces lo
/// mismo. Aparte como función pura para poder probarla sin necesitar un
/// `AudioPlayerHandler` real (que arrastra `just_audio`/canales de
/// plataforma, y para el que este proyecto no tiene ningún fake de test).
List<RemoteTrack> missingPlaylistEntries(RemotePlaylist remote, List<Song> existingSongs) {
  final existingUrls = existingSongs.map((s) => s.sourceUrl).whereType<String>().toSet();
  return remote.entries.where((e) => !existingUrls.contains(e.sourceUrl)).toList();
}

class PlaylistDetailScreen extends StatefulWidget {
  final String playlistId;

  const PlaylistDetailScreen({super.key, required this.playlistId});

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> with PlaylistDetailMixin {
  @override
  String get playlistId => widget.playlistId;

  @override
  Widget build(BuildContext context) {
    final musicProvider = Provider.of<MusicProvider>(context);
    final audioHandler = Provider.of<AudioPlayerHandler>(context);
    final l10n = AppLocalizations.of(context)!;

    // Fetch the active playlist metadata.
    //
    // Esto era un `firstWhere` cuyo `orElse` —el camino para "no encontrada"—
    // repetía la MISMA búsqueda sin `orElse`, así que lanzaba StateError justo en
    // el caso que pretendía cubrir; y su otra rama, `playlists.first`, lanzaba
    // igual si no quedaba ninguna playlist. Borrar la playlist que estabas viendo
    // reventaba `build()` con pantalla roja.
    final matches =
        musicProvider.playlists.where((p) => p.id == widget.playlistId);
    if (matches.isEmpty) {
      return _PlaylistGoneScaffold();
    }
    final playlist = matches.first;
    if (playlist.isOnline) return OnlinePlaylistDetailScreen(playlistId: playlist.id);

    // Se ordena antes de filtrar para que lo visible siga el mismo orden que la
    // cola, que es siempre la playlist entera.
    final allSongs = musicProvider.currentPlaylistSongs;
    final ordered = orderedSongs(allSongs);
    final filteredSongs = filterSongsByQuery(ordered, songQuery);

    return Scaffold(
      extendBodyBehindAppBar: true,
      bottomNavigationBar: rematchMode
          ? RematchSelectionBar(
              selectedCount: rematchSelected.length,
              totalCount: filteredSongs.length,
              onToggleAll: () => setState(() {
                final ids = filteredSongs.map((s) => s.id);
                if (ids.every(rematchSelected.contains)) {
                  rematchSelected.removeAll(ids);
                } else {
                  rematchSelected.addAll(ids);
                }
              }),
              onConfirm: () => runRematch(allSongs),
              onCancel: exitRematchMode,
            )
          : null,
      appBar: AppBar(
        title: Text(
          rematchMode ? l10n.rematchSelectedCount(rematchSelected.length) : playlist.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (!rematchMode && allSongs.isNotEmpty)
            IconButton(
              key: const Key('rematch_button'),
              icon: const Icon(Icons.manage_search_rounded),
              tooltip: l10n.rematchTooltip,
              onPressed: () => setState(() {
                rematchMode = true;
                isReordering = false;
                rematchSelected.clear();
              }),
            ),
          if (playlist.originalUrl != null && playlist.originalUrl!.isNotEmpty)
            IconButton(
              icon: isUpdatingFromYoutube
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded),
              tooltip: l10n.playlistUpdateFromYoutube,
              onPressed: isUpdatingFromYoutube ? null : () => updateFromYoutube(playlist),
            ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort_rounded),
            tooltip: l10n.playlistSortTooltip,
            onSelected: (value) {
              setState(() {
                sortBy = value;
              });
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'manual',
                child: Row(
                  children: [
                    const Icon(Icons.list_rounded),
                    const SizedBox(width: 12),
                    Text(l10n.playlistSortImportOrder),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'artist',
                child: Row(
                  children: [
                    const Icon(Icons.person_rounded),
                    const SizedBox(width: 12),
                    Text(l10n.playlistSortArtist),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'title',
                child: Row(
                  children: [
                    const Icon(Icons.music_note_rounded),
                    const SizedBox(width: 12),
                    Text(l10n.playlistSortTitle),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'duration',
                child: Row(
                  children: [
                    const Icon(Icons.timer_rounded),
                    const SizedBox(width: 12),
                    Text(l10n.playlistSortDuration),
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            icon: Icon(isReordering ? Icons.done : Icons.edit_outlined),
            tooltip: isReordering ? l10n.playlistFinishEditing : l10n.playlistModifyOrder,
            onPressed: () {
              setState(() {
                isReordering = !isReordering;
                if (isReordering) {
                  sortBy = 'manual'; // Force manual sort for reordering
                }
              });
            },
          ),
        ],
      ),
      body: Container(
        decoration: AppTheme.gradientScaffold(),
        child: Stack(
          children: [
            Column(
              children: [
                if (allSongs.length >= 2)
                  Padding(
                    padding: const EdgeInsets.only(top: 92),
                    child: PlaylistTransitionsEntry(playlistId: playlist.id, playlistName: playlist.name, songs: allSongs),
                  ),
                // Sleek premium search field
                if (allSongs.isNotEmpty) _buildSearchField(topMargin: allSongs.length >= 2 ? 8 : 100),
                // Playlist songs list
                Expanded(
              child: allSongs.isEmpty
                  ? _buildEmptyState()
                  : filteredSongs.isEmpty
                      ? _buildNoResultsState()
                      : rematchMode
                          ? RematchSelectionList(
                              songs: filteredSongs,
                              selected: rematchSelected,
                              onToggle: (id) => setState(() {
                                if (!rematchSelected.add(id)) rematchSelected.remove(id);
                              }),
                            )
                      : isReordering
                          ? ReorderableListView.builder(
                              padding: const EdgeInsets.only(top: 8, bottom: 90),
                              itemCount: filteredSongs.length,
                              onReorder: (oldIndex, newIndex) => reorderVisible(filteredSongs, oldIndex, newIndex),
                              itemBuilder: (context, index) {
                                final song = filteredSongs[index];
                                return Container(
                                  key: Key(song.id),
                                  color: Colors.transparent, // Need color for ReorderableListView dragging
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: SongTile(
                                          song: song,
                                          isPlaying: false,
                                          index: index,
                                          onTap: () {},
                                        ),
                                      ),
                                      Padding(
                                        padding: EdgeInsets.symmetric(horizontal: 16.0),
                                        child: Icon(Icons.drag_handle, color: AppColors.ink54),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.only(top: 8, bottom: 90),
                              itemCount: filteredSongs.length,
                              itemBuilder: (context, index) {
                                final song = filteredSongs[index];

                                return StreamBuilder<MediaItem?>(
                                  stream: audioHandler.mediaItem,
                                  builder: (context, mediaSnapshot) {
                                    final activeItem = mediaSnapshot.data;
                                    final isPlaying = activeItem?.id == song.id;

                                    return Dismissible(
                                      key: Key(song.id),
                                      direction: DismissDirection.horizontal,
                                      background: Container(
                                        color: Colors.blueAccent[700],
                                        alignment: Alignment.centerLeft,
                                        padding: const EdgeInsets.only(left: 24),
                                        margin: const EdgeInsets.symmetric(
                                            horizontal: 16, vertical: 6),
                                        child: Icon(
                                          Icons.queue_music_rounded,
                                          color: Colors.white,
                                          size: 28,
                                        ),
                                      ),
                                      secondaryBackground: Container(
                                        color: AppColors.dangerStrong,
                                        alignment: Alignment.centerRight,
                                        padding: const EdgeInsets.only(right: 24),
                                        margin: const EdgeInsets.symmetric(
                                            horizontal: 16, vertical: 6),
                                        child: Icon(
                                          Icons.delete_sweep,
                                          color: Colors.white,
                                          size: 28,
                                        ),
                                      ),
                                      confirmDismiss: (direction) async {
                                        if (direction == DismissDirection.startToEnd) {
                                          await playNext(song, playlist.name);
                                          return false;
                                        }
                                        return true;
                                      },
                                      onDismissed: (_) => removeSongWithUndo(song),
                                      child: SongTile(
                                        song: song,
                                        isPlaying: isPlaying,
                                        index: index,
                                        onTap: () => playSong(
                                            audioHandler, ordered, song, playlist.name),
                                        onLongPress: () => showSongActions(
                                            context, audioHandler, musicProvider, song),
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                ),
              ],
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: MiniPlayer(),
            ),
          ],
        ),
      ),
    );
  }



  Widget _buildSearchField({double topMargin = 100}) {
    return Container(
      margin: EdgeInsets.fromLTRB(kScreenGutter, topMargin, kScreenGutter, 8),
      decoration: AppTheme.glassCard(),
      child: TextField(
        controller: songSearchController,
        style: TextStyle(color: AppColors.onSurface),
        decoration: InputDecoration(
          hintText: AppLocalizations.of(context)!.playlistSearchHint,
          hintStyle: TextStyle(color: AppColors.grey(600), fontSize: 14),
          prefixIcon: Icon(Icons.search, color: AppTheme.primaryLight),
          suffixIcon: songQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.clear, color: AppColors.ink70),
                  onPressed: () => songSearchController.clear(),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.music_off_outlined,
              size: 70,
              color: AppColors.grey(800),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.playlistEmptyTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.playlistEmptyBody,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.grey(500),
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoResultsState() {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off_outlined,
              size: 60,
              color: AppColors.grey(800),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.playlistNoResultsTitle,
              style: TextStyle(
                color: AppColors.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.playlistNoResultsBody(songQuery),
              style: TextStyle(
                color: AppColors.grey(500),
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pantalla mínima para cuando la playlist que se estaba viendo ya no existe
/// (borrada desde otra pantalla mientras esta seguía en la pila de navegación).
///
/// Antes esto no existía y el caso terminaba en StateError dentro de `build()`.
/// Se resuelve con una salida explícita en vez de intentar adivinar otra
/// playlist, que es lo que hacía el `orElse` roto: mostrar contenido de una
/// playlist distinta a la que el usuario abrió sería peor que decirle la verdad.
class _PlaylistGoneScaffold extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.playlistGoneTitle)),
      body: Container(
        decoration: AppTheme.gradientScaffold(),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.playlist_remove_rounded,
                  size: 56,
                  color: AppColors.ink(0.35),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.playlistGoneBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.ink(0.7),
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.commonBack),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
