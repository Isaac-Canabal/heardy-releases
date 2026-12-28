import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../screens/explore_artist_screen.dart';
import '../../screens/explore_collection_screen.dart';
import '../../screens/logic/search_flow_mixin.dart';
import '../../services/audio_player_handler.dart';
import '../../services/download_source.dart';
import '../../services/explore_logic.dart';
import '../../services/remote_track_actions.dart' show formatTrackDuration;
import '../../services/stream_resolver.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/mini_player.dart';
import '../../widgets/remote_track_actions_mixin.dart';
import 'gota_icons.dart';
import 'gota_palette.dart';
import 'gota_strings.dart';
import 'gota_widgets.dart';

class GotaSearch extends StatefulWidget {
  final String? initialQuery;
  const GotaSearch({super.key, this.initialQuery});

  @override
  State<GotaSearch> createState() => _GotaSearchState();
}

class _GotaSearchState extends State<GotaSearch>
    with RemoteTrackActionsMixin<GotaSearch>, SearchFlowMixin<GotaSearch> {
  @override
  String? get initialSearchQuery => widget.initialQuery;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    syncLibrary();
    final local = searchScope == SearchScope.local;
    return GotaStatusBar(
      onDark: false,
      child: Scaffold(
        backgroundColor: tones.paper,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          child: Row(
                            children: [
                              GotaRound(GotaIcons.back,
                                  key: const Key('search_back_button'),
                                  label: GotaStrings.back.of(context),
                                  onTap: () => Navigator.of(context).maybePop()),
                              const SizedBox(width: 10),
                              Expanded(
                                child: GotaField(
                                  fieldKey: const Key('search_field'),
                                  controller: searchController,
                                  hint: local ? l10n.searchLocalHint : l10n.searchYoutubeHint,
                                  autofocus: widget.initialQuery == null,
                                  onChanged: onSearchChanged,
                                  trailing: searchController.text.isEmpty
                                      ? null
                                      : GotaRound(GotaIcons.close,
                                          outline: false,
                                          label: MaterialLocalizations.of(context).clearButtonTooltip,
                                          onTap: () {
                                            searchController.clear();
                                            onSearchChanged('');
                                          }),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: GuideTarget(
                            GuideTargetId.searchScope,
                            child: GotaSegments<SearchScope>(
                              options: {
                                SearchScope.local: l10n.searchLocalTab,
                                SearchScope.youtube: l10n.searchInternetTab,
                              },
                              value: searchScope,
                              keyOf: (s) => Key('gota_scope_${s.name}'),
                              onChanged: switchSearchScope,
                            ),
                          ),
                        ),
                        if (!local)
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                            child: Row(
                              children: [
                                for (final (kind, label) in [
                                  (SearchKind.songs, l10n.searchKindSongs),
                                  (SearchKind.playlists, l10n.searchKindPlaylists),
                                  (SearchKind.albums, l10n.searchKindAlbums),
                                  (SearchKind.artists, l10n.searchKindArtists),
                                ])
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: GotaPill(label,
                                        key: Key('search_kind_${kind.name}'),
                                        selected: searchKind == kind,
                                        onTap: () => switchSearchKind(kind)),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 8),
                        Expanded(child: local ? _local(l10n, tones) : _internet(l10n, tones)),
                      ],
                    ),
                  ),
                ),
              ),
              MediaQuery.removePadding(context: context, removeTop: true, child: const MiniPlayer()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hint(String title, String body) =>
      Center(child: SingleChildScrollView(child: GotaEmpty(title: title, body: body)));

  Widget _local(AppLocalizations l10n, GotaTones tones) {
    if (libraryLoading) return Center(child: CircularProgressIndicator(color: tones.mark));
    if (searchQuery.isEmpty) return _hint(l10n.searchLocalEmptyTitle, l10n.searchLocalEmptySubtitle);
    final results = localMatches();
    if (results.isEmpty) return _hint(l10n.playlistNoResultsTitle, l10n.searchNoResultsSubtitle(searchQuery));
    final handler = context.read<AudioPlayerHandler>();
    return StreamBuilder<MediaItem?>(
      stream: handler.mediaItem,
      initialData: handler.mediaItem.value,
      builder: (context, playing) => ListView.builder(
        padding: const EdgeInsets.only(bottom: 20),
        itemCount: results.length,
        itemBuilder: (context, i) {
          final song = results[i];
          return GotaRow(
            leading: GotaCover(seed: song.id, artPath: song.artPath, size: 48),
            title: song.title,
            subtitle: song.artist,
            time: song.duration > 0 ? formatTrackDuration(song.duration) : null,
            active: playing.data?.id == song.id,
            onTap: () => playLocalResult(song, results),
          );
        },
      ),
    );
  }

  Widget _internet(AppLocalizations l10n, GotaTones tones) {
    if (searchQuery.isEmpty) return _hint(l10n.searchYoutubeEmptyTitle, l10n.searchYoutubeEmptySubtitle);
    final songs = searchKind == SearchKind.songs;
    final nothing = songs ? youtubeResults.isEmpty : exploreResults.isEmpty;
    if (youtubeLoading && nothing) return Center(child: CircularProgressIndicator(color: tones.mark));
    if (youtubeError != null) return _hint(l10n.searchFailedTitle, youtubeError!);
    if (nothing) return _hint(l10n.playlistNoResultsTitle, l10n.searchNoResultsSubtitle(searchQuery));
    if (!songs) return _collections();
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 20),
      itemCount: youtubeResults.length,
      itemBuilder: (context, i) {
        final track = youtubeResults[i];
        final loading = streamingTrackId == track.id;
        return GotaRow(
          leading: GotaCover(seed: track.id, artUrl: track.thumbnailUrl, size: 48),
          title: track.title,
          subtitle: [track.artist, if (track.durationSeconds > 0) formatTrackDuration(track.durationSeconds)]
              .where((s) => s.isNotEmpty)
              .join(', '),
          onTap: () => downloadRemoteTrack(track),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (streamingSupported)
                loading
                    ? SizedBox.square(
                        dimension: 48,
                        child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: CircularProgressIndicator(strokeWidth: 3, color: tones.mark)))
                    : GotaRound(GotaIcons.play,
                        outline: false, label: l10n.searchListenTooltip, onTap: () => listenRemoteTrack(track)),
              GotaRound(GotaIcons.download,
                  label: l10n.importDownloadButton, onTap: () => downloadRemoteTrack(track)),
              const SizedBox(width: 6),
            ],
          ),
        );
      },
    );
  }

  Widget _collections() {
    final found = exploreResults;
    final source = context.read<DownloadSource>();
    void open(Widget Function() screen) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen()));
    Widget tile(String id, String title, String subtitle, String art, VoidCallback onTap) => GotaRow(
          key: ValueKey(id),
          leading: GotaCover(seed: id, artUrl: art, size: 48),
          title: title,
          subtitle: subtitle.isEmpty ? null : subtitle,
          trailing: const Padding(padding: EdgeInsets.all(12), child: GotaIcon(GotaIcons.forward)),
          onTap: onTap,
        );
    return ListView(
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        for (final p in found.playlists)
          tile(
            'playlist_${p.playlistId}',
            p.title,
            p.subtitle,
            p.thumbnailUrl,
            () => open(() => ExploreCollectionScreen(
                title: p.title, thumbnailUrl: p.thumbnailUrl, loader: () => source.explorePlaylist(p.playlistId))),
          ),
        for (final a in found.albums)
          tile(
            'album_${a.browseId}',
            a.title,
            [a.artist, a.year].where((s) => s.isNotEmpty).join(', '),
            a.thumbnailUrl,
            () => open(() => ExploreCollectionScreen(
                title: a.title,
                subtitle: a.artist,
                thumbnailUrl: a.thumbnailUrl,
                loader: () => source.exploreAlbum(a.browseId))),
          ),
        for (final h in found.artists)
          tile(
            'artist_${h.channelId}',
            h.name,
            h.subscribers,
            h.thumbnailUrl,
            () => Navigator.of(context).push(ExploreArtistScreen.route(
                name: h.name,
                channelId: h.channelId,
                thumbnailUrl: h.thumbnailUrl,
                loader: () => source.exploreArtist(h.channelId))),
          ),
      ],
    );
  }
}
