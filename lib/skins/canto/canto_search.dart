import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/song.dart';
import '../../screens/explore_artist_screen.dart';
import '../../screens/explore_collection_screen.dart';
import '../../screens/logic/search_flow_mixin.dart';
import '../../services/download_source.dart';
import '../../services/explore_logic.dart';
import '../../services/stream_resolver.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/mini_player.dart';
import '../../widgets/remote_track_actions_mixin.dart';
import 'canto_gaps.dart';
import 'canto_logic.dart';
import 'canto_options.dart';
import 'canto_spine.dart';
import 'canto_strings.dart';
import 'canto_widgets.dart';

class CantoSearch extends StatefulWidget {
  final String? initialQuery;
  const CantoSearch({super.key, this.initialQuery});

  @override
  State<CantoSearch> createState() => _CantoSearchState();
}

class _CantoSearchState extends State<CantoSearch> with RemoteTrackActionsMixin<CantoSearch>, SearchFlowMixin<CantoSearch> {
  @override
  String? get initialSearchQuery => widget.initialQuery;

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    syncLibrary();
    final local = searchScope == SearchScope.local;
    return Scaffold(
      backgroundColor: look.wall.wall,
      bottomNavigationBar: const MiniPlayer(),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, kCantoGutter, 0),
                  child: Row(children: [
                    IconButton(
                      key: const Key('search_back_button'),
                      tooltip: l10n.commonBack,
                      icon: Icon(Icons.arrow_back_rounded, color: look.ink),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        key: const Key('search_field'),
                        controller: searchController,
                        autofocus: widget.initialQuery == null,
                        onChanged: onSearchChanged,
                        textInputAction: TextInputAction.search,
                        style: TextStyle(color: look.ink),
                        decoration: InputDecoration(
                          hintText: local ? l10n.searchLocalHint : l10n.searchYoutubeHint,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                          suffixIcon: searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
                                  icon: Icon(Icons.close_rounded, color: look.ink),
                                  onPressed: () {
                                    searchController.clear();
                                    onSearchChanged('');
                                  },
                                ),
                        ),
                      ),
                    ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(kCantoGutter - 8, 4, kCantoGutter, 0),
                  child: GuideTarget(
                    GuideTargetId.searchScope,
                    child: Row(children: [
                      Flexible(child: CantoLink(l10n.searchLocalTab, selected: local, onTap: () => switchSearchScope(SearchScope.local))),
                      Flexible(child: CantoLink(l10n.searchInternetTab, selected: !local, onTap: () => switchSearchScope(SearchScope.youtube))),
                    ]),
                  ),
                ),
                if (!local)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: kCantoGutter),
                    child: Row(children: [
                      for (final (kind, label) in [
                        (SearchKind.songs, l10n.searchKindSongs),
                        (SearchKind.playlists, l10n.searchKindPlaylists),
                        (SearchKind.albums, l10n.searchKindAlbums),
                        (SearchKind.artists, l10n.searchKindArtists),
                      ])
                        Padding(padding: const EdgeInsets.only(right: 3), child: _kind(look, kind, label)),
                    ]),
                  ),
                const SizedBox(height: 8),
                Expanded(child: local ? _library(look, l10n) : _internet(look, l10n)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _kind(CantoLook look, SearchKind kind, String label) {
    final on = searchKind == kind;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        key: Key('search_kind_${kind.name}'),
        color: on ? look.ink : look.barSoft,
        child: InkWell(
          onTap: () => switchSearchKind(kind),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.center,
            child: Text(label, style: TextStyle(color: on ? look.wall.wall : look.ink, fontSize: 14, fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }

  Widget _library(CantoLook look, AppLocalizations l10n) {
    if (libraryLoading) return const Center(child: CircularProgressIndicator());
    if (searchQuery.isEmpty) return CantoEmpty(title: l10n.searchLocalEmptyTitle, body: l10n.searchLocalEmptySubtitle);
    final List<Song> found = localMatches();
    if (found.isEmpty) return _nothing(l10n);
    final metrics = SpineMetrics(look, const {});
    return CantoNow(
      builder: (context, now) => ListView.builder(
        padding: const EdgeInsets.fromLTRB(kCantoGutter, 4, kCantoGutter, 20),
        itemExtent: 55,
        itemCount: found.length,
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Semantics(
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => playLocalResult(found[i], found),
              child: CantoLyingSpine(item: SpineItem.of(found[i]), metrics: metrics, playing: found[i].id == now?.id, shelfId: 'buscar'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _nothing(AppLocalizations l10n) => CantoEmpty(title: l10n.playlistNoResultsTitle, body: l10n.searchNoResultsSubtitle(searchQuery));

  Widget _internet(CantoLook look, AppLocalizations l10n) {
    if (searchQuery.isEmpty) return CantoEmpty(title: l10n.searchYoutubeEmptyTitle, body: l10n.searchYoutubeEmptySubtitle);
    final songs = searchKind == SearchKind.songs;
    final none = songs ? youtubeResults.isEmpty : exploreResults.isEmpty;
    if (youtubeLoading && none) return const Center(child: CircularProgressIndicator());
    if (youtubeError != null) return CantoEmpty(title: l10n.searchFailedTitle, body: youtubeError);
    if (none) return _nothing(l10n);
    const pad = EdgeInsets.fromLTRB(kCantoGutter, 0, kCantoGutter - 8, 20);
    if (songs) {
      return ListView.builder(
        padding: pad,
        itemCount: youtubeResults.length,
        itemBuilder: (context, i) {
          final t = youtubeResults[i];
          return _row(
            look,
            item: spineOfTrack(t),
            title: t.title,
            subtitle: '${t.artist}   ${cantoClock(t.durationSeconds)}',
            onTap: streamingSupported ? () => listenRemoteTrack(t) : () => downloadRemoteTrack(t),
            trailing: [
              if (streamingTrackId == t.id)
                const Padding(padding: EdgeInsets.all(12), child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)))
              else if (streamingSupported)
                IconButton(tooltip: CantoStrings.listen.of(context), icon: Icon(Icons.hearing_rounded, color: look.ink), onPressed: () => listenRemoteTrack(t)),
              IconButton(tooltip: CantoStrings.bring.of(context), icon: Icon(Icons.add_rounded, color: look.ink), onPressed: () => downloadRemoteTrack(t)),
            ],
          );
        },
      );
    }
    final source = context.read<DownloadSource>();
    void open(Route<void> route) => Navigator.of(context).push(route);
    final r = exploreResults;
    SpineItem cover(String id, String title, String url) => SpineItem(id: id, title: title, artist: '', seconds: 0, artUrl: url);
    return ListView(
      padding: pad,
      children: [
        for (final p in r.playlists)
          _row(look,
              item: cover(p.playlistId, p.title, p.thumbnailUrl),
              title: p.title,
              subtitle: p.subtitle,
              onTap: () => open(MaterialPageRoute(
                  builder: (_) => ExploreCollectionScreen(title: p.title, thumbnailUrl: p.thumbnailUrl, loader: () => source.explorePlaylist(p.playlistId))))),
        for (final a in r.albums)
          _row(look,
              item: cover(a.browseId, a.title, a.thumbnailUrl),
              title: a.title,
              subtitle: [a.artist, a.year].where((s) => s.isNotEmpty).join('   '),
              onTap: () => open(MaterialPageRoute(
                  builder: (_) =>
                      ExploreCollectionScreen(title: a.title, subtitle: a.artist, thumbnailUrl: a.thumbnailUrl, loader: () => source.exploreAlbum(a.browseId))))),
        for (final h in r.artists)
          _row(look,
              item: cover(h.channelId, h.name, h.thumbnailUrl),
              title: h.name,
              subtitle: h.subscribers,
              onTap: () => open(ExploreArtistScreen.route(
                  name: h.name, channelId: h.channelId, thumbnailUrl: h.thumbnailUrl, loader: () => source.exploreArtist(h.channelId)))),
      ],
    );
  }

  Widget _row(CantoLook look, {required SpineItem item, required String title, required String subtitle, required VoidCallback onTap, List<Widget> trailing = const []}) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            CantoCover.item(item, size: 60, look: look),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink, fontSize: 15, fontWeight: FontWeight.w700)),
                if (subtitle.isNotEmpty) Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink2, fontSize: 13)),
              ]),
            ),
            ...trailing,
          ]),
        ),
      );
}
