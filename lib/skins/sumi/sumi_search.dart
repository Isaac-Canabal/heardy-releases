import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/song.dart';
import '../../screens/explore_artist_screen.dart';
import '../../screens/explore_collection_screen.dart';
import '../../screens/logic/search_flow_mixin.dart';
import '../../screens/now_playing_screen.dart' show SmartAlbumArt;
import '../../services/download_source.dart';
import '../../services/explore_logic.dart' show SearchKind;
import '../../services/stream_resolver.dart' show streamingSupported;
import '../../widgets/guide_target.dart';
import '../../widgets/remote_track_actions_mixin.dart';
import '../../widgets/remote_track_tile.dart';
import '../skin_page.dart';
import 'sumi_look.dart';
import 'sumi_parts.dart';
import 'sumi_playback.dart';
import 'sumi_print.dart';
import 'sumi_shell.dart';
import 'sumi_strings.dart';

class SumiSearch extends StatefulWidget {
  final String? initialQuery;
  const SumiSearch({super.key, this.initialQuery});
  @override
  State<SumiSearch> createState() => _SumiSearchState();
}

class _SumiSearchState extends State<SumiSearch>
    with RemoteTrackActionsMixin<SumiSearch>, SearchFlowMixin<SumiSearch> {
  @override
  String? get initialSearchQuery => widget.initialQuery;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final paper = SumiLook.of(context).paper;
    syncLibrary();
    final results = localMatches();
    final local = searchScope == SearchScope.local;
    final desktop = SkinShellScope.maybeOf(context)?.isDesktop ?? false;
    return Scaffold(
      backgroundColor: paper.paper,
      body: SumiPaperBox(
        color: paper.paper,
        child: SafeArea(
          child: Column(children: [
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SumiHead(l10n.searchTitle, backKey: const Key('search_back_button')),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: sumiGutter),
                      child: SumiField(
                        fieldKey: const Key('search_field'),
                        controller: searchController,
                        hint: local ? l10n.searchLocalHint : l10n.searchYoutubeHint,
                        onChanged: onSearchChanged,
                        trailing: searchController.text.isEmpty
                            ? null
                            : SumiTool(SumiGlyph.cerrar,
                                label: SumiStrings.clear.of(context), color: paper.text, size: 18, onTap: () {
                                searchController.clear();
                                onSearchChanged('');
                              }),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(sumiGutter, 12, sumiGutter, 6),
                      child: GuideTarget(
                        GuideTargetId.searchScope,
                        child: SumiTabs<SearchScope>(
                          items: [
                            (SearchScope.local, l10n.searchLocalTab),
                            (SearchScope.youtube, l10n.searchInternetTab),
                          ],
                          value: searchScope,
                          color: paper.text,
                          onChanged: switchSearchScope,
                        ),
                      ),
                    ),
                    if (!local) _kinds(l10n, paper),
                    Expanded(child: local ? _local(l10n, results) : _remote(l10n)),
                  ]),
                ),
              ),
            ),
            if (!desktop) const SumiMiniPlayer(),
          ]),
        ),
      ),
    );
  }

  Widget _kinds(AppLocalizations l10n, SumiPaper paper) {
    final labels = {
      SearchKind.songs: l10n.searchKindSongs,
      SearchKind.playlists: l10n.searchKindPlaylists,
      SearchKind.albums: l10n.searchKindAlbums,
      SearchKind.artists: l10n.searchKindArtists,
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(children: [
        for (final kind in SearchKind.values)
          Semantics(
            button: true,
            selected: searchKind == kind,
            child: SumiTap(
              key: Key('search_kind_${kind.name}'),
              onTap: () => switchSearchKind(kind),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  labels[kind]!,
                  style: sumiText(16, searchKind == kind ? paper.text : paper.text2,
                      weight: searchKind == kind ? FontWeight.w700 : FontWeight.w500),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _hint(String title, String body, {SumiEarth earth = SumiEarth.indigo}) => Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(child: SumiEmpty(title: title, body: body, earth: earth)),
      );

  Widget _local(AppLocalizations l10n, List<Song> results) {
    if (libraryLoading) return const SumiLoading();
    if (searchQuery.isEmpty) return _hint(l10n.searchLocalEmptyTitle, l10n.searchLocalEmptySubtitle);
    if (results.isEmpty) return _hint(l10n.playlistNoResultsTitle, l10n.searchNoResultsSubtitle(searchQuery));
    return SumiNowItem(
      builder: (context, _, item) => ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
        itemCount: results.length,
        itemBuilder: (context, i) => SumiSongRow(
          title: results[i].title,
          artist: results[i].artist.isEmpty ? l10n.commonUnknownArtist : results[i].artist,
          time: results[i].duration > 0 ? sumiTime(results[i].duration) : null,
          current: results[i].id == item?.id,
          cover: (path: results[i].artPath, url: null),
          onTap: () => playLocalResult(results[i], results),
        ),
      ),
    );
  }

  Widget _remote(AppLocalizations l10n) {
    if (searchQuery.isEmpty) return _hint(l10n.searchYoutubeEmptyTitle, l10n.searchYoutubeEmptySubtitle);
    final songs = searchKind == SearchKind.songs;
    final r = exploreResults;
    final empty = songs ? youtubeResults.isEmpty : r.isEmpty;
    if (youtubeLoading && empty) return const SumiLoading();
    if (youtubeError != null) return _hint(l10n.searchFailedTitle, youtubeError!, earth: SumiEarth.barro);
    if (empty) return _hint(l10n.playlistNoResultsTitle, l10n.searchNoResultsSubtitle(searchQuery));
    if (songs) {
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(sumiGutter, 4, sumiGutter, 20),
        itemCount: youtubeResults.length,
        itemBuilder: (context, i) => RemoteTrackTile(
          track: youtubeResults[i],
          onDownload: () => downloadRemoteTrack(youtubeResults[i]),
          onListen: streamingSupported ? () => listenRemoteTrack(youtubeResults[i]) : null,
          isLoadingStream: streamingTrackId == youtubeResults[i].id,
        ),
      );
    }
    final source = context.read<DownloadSource>();
    void open(Route<void> route) => Navigator.of(context).push(route);
    Widget row(String id, String title, String note, String art, VoidCallback onTap) => SumiSongRow(
          key: ValueKey(id),
          title: title,
          artist: note,
          leading: SmartAlbumArt(artPath: '', artUrl: art.isEmpty ? null : art, title: title, size: 52),
          trailing: const Padding(padding: EdgeInsets.all(12), child: SumiIcon(SumiGlyph.adelante, size: 16)),
          onTap: onTap,
        );
    return ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 20), children: [
      for (final p in r.playlists)
        row('playlist_${p.playlistId}', p.title, p.subtitle, p.thumbnailUrl,
            () => open(MaterialPageRoute(
                builder: (_) => ExploreCollectionScreen(
                    title: p.title,
                    thumbnailUrl: p.thumbnailUrl,
                    loader: () => source.explorePlaylist(p.playlistId))))),
      for (final a in r.albums)
        row('album_${a.browseId}', a.title, [a.artist, a.year].where((s) => s.isNotEmpty).join(', '), a.thumbnailUrl,
            () => open(MaterialPageRoute(
                builder: (_) => ExploreCollectionScreen(
                    title: a.title,
                    subtitle: a.artist,
                    thumbnailUrl: a.thumbnailUrl,
                    loader: () => source.exploreAlbum(a.browseId))))),
      for (final h in r.artists)
        row('artist_${h.channelId}', h.name, h.subscribers, h.thumbnailUrl,
            () => open(ExploreArtistScreen.route(
                name: h.name,
                channelId: h.channelId,
                thumbnailUrl: h.thumbnailUrl,
                loader: () => source.exploreArtist(h.channelId)))),
    ]);
  }
}
