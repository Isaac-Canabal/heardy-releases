import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../screens/explore_artist_screen.dart';
import '../../screens/explore_collection_screen.dart';
import '../../screens/logic/search_flow_mixin.dart';
import '../../services/download_source.dart';
import '../../services/explore_logic.dart';
import '../../services/stream_resolver.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/remote_track_actions_mixin.dart';
import 'bastidor_strings.dart';
import 'explore_page.dart';
import 'folder_page.dart';
import 'rack_kit.dart';
import 'rack_look.dart';
import 'rack_now.dart';

class SearchPage extends StatefulWidget {
  final String? initialQuery;
  const SearchPage({super.key, this.initialQuery});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage>
    with RemoteTrackActionsMixin<SearchPage>, SearchFlowMixin<SearchPage> {
  @override
  String? get initialSearchQuery => widget.initialQuery;

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    syncLibrary();
    final online = searchScope == SearchScope.youtube;
    return RackScaffold(
      title: l10n.searchTitle,
      backKey: const Key('search_back_button'),
      body: Column(children: [
        Padding(
          padding: EdgeInsets.fromLTRB(look.margin, 0, look.margin, look.gap),
          child: Column(children: [
            RackField(
              fieldKey: const Key('search_field'),
              controller: searchController,
              hint: online ? l10n.searchYoutubeHint : l10n.searchLocalHint,
              autofocus: widget.initialQuery == null,
              clearTooltip: BastidorStrings.clear.of(context),
              onChanged: onSearchChanged,
            ),
            const SizedBox(height: 6),
            GuideTarget(
              GuideTargetId.searchScope,
              child: RackChoice<SearchScope>(
                items: [
                  (SearchScope.local, l10n.searchLocalTab),
                  (SearchScope.youtube, l10n.searchInternetTab),
                ],
                selected: searchScope,
                onSelected: switchSearchScope,
              ),
            ),
            if (online) ...[
              const SizedBox(height: 6),
              RackChoice<SearchKind>(
                items: [
                  (SearchKind.songs, l10n.searchKindSongs),
                  (SearchKind.playlists, l10n.searchKindPlaylists),
                  (SearchKind.albums, l10n.searchKindAlbums),
                  (SearchKind.artists, l10n.searchKindArtists),
                ],
                keyOf: (kind) => Key('search_kind_${kind.name}'),
                selected: searchKind,
                onSelected: switchSearchKind,
              ),
            ],
          ]),
        ),
        Expanded(child: online ? _online(look, l10n) : _local(look, l10n)),
      ]),
    );
  }

  Widget _hint(RackLook look, IconData icon, String title, String body) => SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: look.margin),
        child: SizedBox(width: double.infinity, child: RackNotice(icon: icon, title: title, body: body)),
      );

  EdgeInsets _padding(RackLook look) => EdgeInsets.fromLTRB(look.margin, 0, look.margin, 20);

  Widget _local(RackLook look, AppLocalizations l10n) {
    final results = localMatches();
    if (searchQuery.isEmpty) {
      return _hint(look, Icons.search_sharp, l10n.searchLocalEmptyTitle, l10n.searchLocalEmptySubtitle);
    }
    if (libraryLoading) return const Center(child: CircularProgressIndicator());
    if (results.isEmpty) return _nothing(look, l10n);
    return NowBuilder(
      builder: (context, _, item) => ListView.builder(
        padding: _padding(look),
        itemCount: results.length,
        itemBuilder: (context, i) => Padding(
          padding: EdgeInsets.only(bottom: look.gap / 2),
          child: SongRow(
            title: results[i].title,
            artist: results[i].artist,
            seconds: results[i].duration,
            coverPath: results[i].artPath,
            playing: results[i].id == item?.id,
            dimmed: results[i].missing,
            onTap: () => playLocalResult(results[i], results),
          ),
        ),
      ),
    );
  }

  Widget _nothing(RackLook look, AppLocalizations l10n) =>
      _hint(look, Icons.search_off_sharp, l10n.playlistNoResultsTitle, l10n.searchNoResultsSubtitle(searchQuery));

  Widget _online(RackLook look, AppLocalizations l10n) {
    if (searchQuery.isEmpty) {
      return _hint(look, Icons.public_sharp, l10n.searchYoutubeEmptyTitle, l10n.searchYoutubeEmptySubtitle);
    }
    final songs = searchKind == SearchKind.songs;
    final empty = songs ? youtubeResults.isEmpty : exploreResults.isEmpty;
    if (youtubeLoading && empty) return const Center(child: CircularProgressIndicator());
    if (youtubeError != null) {
      return _hint(look, Icons.error_outline_sharp, l10n.searchFailedTitle, youtubeError!);
    }
    if (empty) return _nothing(look, l10n);
    if (songs) {
      return ListView.builder(
        padding: _padding(look),
        itemCount: youtubeResults.length,
        itemBuilder: (context, i) => RemoteRow(
          track: youtubeResults[i],
          loading: streamingTrackId == youtubeResults[i].id,
          onListen: streamingSupported ? () => listenRemoteTrack(youtubeResults[i]) : null,
          onDownload: () => downloadRemoteTrack(youtubeResults[i]),
        ),
      );
    }
    final source = context.read<DownloadSource>();
    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    final rows = [
      for (final e in exploreResults.playlists)
        (
          key: 'playlist_${e.playlistId}',
          title: e.title,
          subtitle: e.subtitle,
          cover: e.thumbnailUrl,
          open: () => open(ExploreCollectionScreen(
              title: e.title, thumbnailUrl: e.thumbnailUrl, loader: () => source.explorePlaylist(e.playlistId))),
        ),
      for (final e in exploreResults.albums)
        (
          key: 'album_${e.browseId}',
          title: e.title,
          subtitle: [e.artist, e.year].where((s) => s.isNotEmpty).join(', '),
          cover: e.thumbnailUrl,
          open: () => open(ExploreCollectionScreen(
              title: e.title,
              subtitle: e.artist,
              thumbnailUrl: e.thumbnailUrl,
              loader: () => source.exploreAlbum(e.browseId))),
        ),
      for (final e in exploreResults.artists)
        (
          key: 'artist_${e.channelId}',
          title: e.name,
          subtitle: e.subscribers,
          cover: e.thumbnailUrl,
          open: () {
            Navigator.of(context).push(ExploreArtistScreen.route(
                name: e.name,
                channelId: e.channelId,
                thumbnailUrl: e.thumbnailUrl,
                loader: () => source.exploreArtist(e.channelId)));
          },
        ),
    ];
    return ListView.builder(
      padding: _padding(look),
      itemCount: rows.length,
      itemBuilder: (context, i) => Padding(
        key: ValueKey(rows[i].key),
        padding: EdgeInsets.only(bottom: look.gap / 2),
        child: SongRow(
          title: rows[i].title,
          artist: rows[i].subtitle,
          seconds: 0,
          coverUrl: rows[i].cover,
          onTap: rows[i].open,
          trailing: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Icon(Icons.chevron_right_sharp, color: look.paint.ink2),
          ),
        ),
      ),
    );
  }
}
