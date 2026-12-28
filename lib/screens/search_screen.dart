
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import '../models/song.dart';
import '../services/audio_player_handler.dart';
import '../services/download_source.dart';
import '../services/explore_logic.dart';
import '../screens/explore_artist_screen.dart';
import '../screens/explore_collection_screen.dart';
import '../services/stream_resolver.dart';
import '../skins/skin_slot.dart';
import '../theme/app_theme.dart';
import '../widgets/mini_player.dart';
import '../widgets/remote_track_actions_mixin.dart';
import '../widgets/remote_track_tile.dart';
import '../widgets/song_tile.dart';
import '../l10n/app_localizations.dart';
import '../widgets/desktop_horizontal_scroller.dart';
import '../widgets/max_width_center.dart';
import '../models/guide.dart';
import '../widgets/guide_target.dart';
import '../theme/app_colors.dart';
import 'logic/search_flow_mixin.dart';

/// Búsqueda con dos pestañas: local (sobre la biblioteca ya indexada, sin
/// red) y YouTube (vía [DownloadSource], para descargar sin tener que pegar
/// una URL). La pestaña local es la que recicló la vieja pantalla de
/// búsqueda de YouTube cuando se podó la capa de descarga (Etapa 5) — filtra
/// en cliente porque una colección personal no necesita paginación ni ida y
/// vuelta a la red.
class SearchScreen extends StatefulWidget {
  /// Con valor, arranca en la pestaña de Internet con esa búsqueda ya lanzada
  /// ("Tus artistas" de Explorar).
  final String? initialQuery;

  /// Abierta como ruta (desde Explorar) y no como pestaña: lleva su propio
  /// fondo y un botón para volver.
  final bool standalone;

  const SearchScreen({super.key, this.initialQuery, this.standalone = false});

  static Route<void> route({String? initialQuery}) => MaterialPageRoute<void>(
        builder: (_) => SkinSlot(
          skinned: (context, skin) => skin.search(context, initialQuery: initialQuery),
          original: (_) => SearchScreen(initialQuery: initialQuery, standalone: true),
        ),
      );

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> with RemoteTrackActionsMixin<SearchScreen>, SearchFlowMixin<SearchScreen> {
  @override
  String? get initialSearchQuery => widget.initialQuery;


  @override
  Widget build(BuildContext context) {
    final audioHandler = context.watch<AudioPlayerHandler>();
    final l10n = AppLocalizations.of(context)!;
    syncLibrary();
    final results = localMatches();

    final body = SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(widget.standalone ? 8 : kScreenGutter, 12, kScreenGutter, 0),
            child: Row(
              children: [
                if (widget.standalone)
                  IconButton(
                    key: const Key('search_back_button'),
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                Text(
                  l10n.searchTitle,
                  style: TextStyle(
                    color: AppColors.onSurface,
                    fontFamily: AppTheme.displayFont, fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(kScreenGutter, 16, kScreenGutter, 0),
            child: GuideTarget(GuideTargetId.searchScope, child: SegmentedButton<SearchScope>(
              segments: [
                ButtonSegment(
                  value: SearchScope.local,
                  icon: const Icon(Icons.folder_rounded, size: 16),
                  label: Text(l10n.searchLocalTab),
                ),
                ButtonSegment(
                  value: SearchScope.youtube,
                  icon: const Icon(Icons.cloud_rounded, size: 16),
                  label: Text(l10n.searchInternetTab),
                ),
              ],
              selected: {searchScope},
              onSelectionChanged: (selection) => switchSearchScope(selection.first),
            )),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(kScreenGutter, 14, kScreenGutter, 8),
            child: TextField(
              key: const Key('search_field'),
              controller: searchController,
              onChanged: onSearchChanged,
              style: TextStyle(color: AppColors.onSurface),
              decoration: InputDecoration(
                hintText: searchScope == SearchScope.local ? l10n.searchLocalHint : l10n.searchYoutubeHint,
                prefixIcon: Icon(Icons.search_rounded, color: AppTheme.primaryLight),
                suffixIcon: searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          searchController.clear();
                          onSearchChanged('');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          if (searchScope == SearchScope.youtube) _buildKindChips(l10n),
          Expanded(
            child: searchScope == SearchScope.local
                ? (libraryLoading ? const Center(child: CircularProgressIndicator()) : _buildLocalContent(results, audioHandler))
                : _buildYoutubeContent(),
          ),
        ],
      ),
    );
    if (!widget.standalone) return body;
    return Scaffold(
      body: Container(
        decoration: AppTheme.gradientScaffold(),
        child: Stack(
          children: [
            body,
            const Positioned(left: 0, right: 0, bottom: 0, child: MiniPlayer()),
          ],
        ),
      ),
    );
  }

  Widget _buildKindChips(AppLocalizations l10n) {
    final labels = {
      SearchKind.songs: l10n.searchKindSongs,
      SearchKind.playlists: l10n.searchKindPlaylists,
      SearchKind.albums: l10n.searchKindAlbums,
      SearchKind.artists: l10n.searchKindArtists,
    };
    return DesktopHorizontalScroller(
      height: 44,
      builder: (context, controller, extra) => ListView(
        controller: controller,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: kScreenGutter).add(extra),
        children: [
          for (final kind in SearchKind.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: Key('search_kind_${kind.name}'),
                label: Text(labels[kind]!),
                selected: searchKind == kind,
                onSelected: (_) => switchSearchKind(kind),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLocalContent(List<Song> results, AudioPlayerHandler audioHandler) {
    final l10n = AppLocalizations.of(context)!;
    if (searchQuery.isEmpty) {
      return _buildHint(Icons.search_rounded, l10n.searchLocalEmptyTitle, l10n.searchLocalEmptySubtitle);
    }
    if (results.isEmpty) {
      return _buildHint(Icons.music_note_outlined, l10n.playlistNoResultsTitle, l10n.searchNoResultsSubtitle(searchQuery));
    }
    return StreamBuilder<MediaItem?>(
      stream: audioHandler.mediaItem,
      builder: (context, snapshot) {
        final currentId = snapshot.data?.id;
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 90),
          itemCount: results.length,
          itemBuilder: (context, index) {
            final song = results[index];
            return SongTile(
              song: song,
              isPlaying: song.id == currentId,
              onTap: () => playLocalResult(song, results),
            );
          },
        );
      },
    );
  }

  Widget _buildYoutubeContent() {
    final l10n = AppLocalizations.of(context)!;
    if (searchQuery.isEmpty) {
      return _buildHint(Icons.cloud_outlined, l10n.searchYoutubeEmptyTitle, l10n.searchYoutubeEmptySubtitle);
    }
    final isSongs = searchKind == SearchKind.songs;
    if (youtubeLoading && (isSongs ? youtubeResults.isEmpty : exploreResults.isEmpty)) {
      return const Center(child: CircularProgressIndicator());
    }
    if (youtubeError != null) {
      return _buildHint(Icons.error_outline_rounded, l10n.searchFailedTitle, youtubeError!);
    }
    if (isSongs ? youtubeResults.isEmpty : exploreResults.isEmpty) {
      return _buildHint(Icons.music_note_outlined, l10n.playlistNoResultsTitle, l10n.searchNoResultsSubtitle(searchQuery));
    }
    if (!isSongs) return _buildExploreResults();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(kScreenGutter, 8, kScreenGutter, 90),
      itemCount: youtubeResults.length,
      itemBuilder: (context, index) => RemoteTrackTile(
        track: youtubeResults[index],
        onDownload: () => downloadRemoteTrack(youtubeResults[index]),
        onListen: streamingSupported ? () => listenRemoteTrack(youtubeResults[index]) : null,
        isLoadingStream: streamingTrackId == youtubeResults[index].id,
      ),
    );
  }

  Widget _buildExploreResults() {
    final r = exploreResults;
    final source = context.read<DownloadSource>();
    final tiles = <Widget>[
      for (final p in r.playlists)
        _ExploreResultTile(
          key: ValueKey('playlist_${p.playlistId}'),
          title: p.title,
          subtitle: p.subtitle,
          thumbnailUrl: p.thumbnailUrl,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ExploreCollectionScreen(
              title: p.title,
              thumbnailUrl: p.thumbnailUrl,
              loader: () => source.explorePlaylist(p.playlistId),
            ),
          )),
        ),
      for (final a in r.albums)
        _ExploreResultTile(
          key: ValueKey('album_${a.browseId}'),
          title: a.title,
          subtitle: [a.artist, a.year].where((s) => s.isNotEmpty).join(' · '),
          thumbnailUrl: a.thumbnailUrl,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ExploreCollectionScreen(
              title: a.title,
              subtitle: a.artist,
              thumbnailUrl: a.thumbnailUrl,
              loader: () => source.exploreAlbum(a.browseId),
            ),
          )),
        ),
      for (final h in r.artists)
        _ExploreResultTile(
          key: ValueKey('artist_${h.channelId}'),
          title: h.name,
          subtitle: h.subscribers,
          thumbnailUrl: h.thumbnailUrl,
          circular: true,
          onTap: () => Navigator.of(context).push(ExploreArtistScreen.route(
            name: h.name,
            channelId: h.channelId,
            thumbnailUrl: h.thumbnailUrl,
            loader: () => source.exploreArtist(h.channelId),
          )),
        ),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(kScreenGutter, 8, kScreenGutter, 90), children: tiles);
  }

  Widget _buildHint(
    IconData icon,
    String title,
    String subtitle, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    // Con el teclado abierto (p. ej. mientras se escribe en el campo de
    // arriba) el alto disponible para este hint se comprime bastante —
    // en un dispositivo real esto desbordaba 7px con un Column normal.
    // SingleChildScrollView + mainAxisSize.min hace que el contenido se
    // pueda desplazar en vez de reventar el layout cuando no entra entero.
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 72, color: AppColors.ink(0.3)),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.ink(0.6), fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.ink(0.35), fontSize: 13),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
                onPressed: onAction,
                child: Text(actionLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExploreResultTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String thumbnailUrl;
  final bool circular;
  final VoidCallback onTap;

  const _ExploreResultTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.thumbnailUrl,
    required this.onTap,
    this.circular = false,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: 52,
      height: 52,
      color: AppColors.ink(0.08),
      child: Icon(circular ? Icons.person_rounded : Icons.library_music_rounded, color: AppColors.ink38),
    );
    final cover = thumbnailUrl.isEmpty
        ? placeholder
        : Image.network(
            thumbnailUrl,
            width: 52,
            height: 52,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => placeholder,
          );
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(borderRadius: BorderRadius.circular(circular ? 26 : 8), child: cover),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.onSurface)),
      subtitle: subtitle.isEmpty
          ? null
          : Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.ink(0.5)),
            ),
      trailing: Icon(Icons.chevron_right_rounded, color: AppColors.ink(0.4)),
      onTap: onTap,
    );
  }
}

/// La búsqueda en la biblioteca local no se recorta: el tope de resultados
/// del ajuste solo aplica a la búsqueda en línea.
List<Song> localSearchMatches(List<Song> songs, String query) {
  if (query.isEmpty) return const [];
  final q = query.toLowerCase();
  return songs.where((s) => s.title.toLowerCase().contains(q) || s.artist.toLowerCase().contains(q)).toList();
}
