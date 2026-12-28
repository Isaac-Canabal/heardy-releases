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
import 'noir_art.dart';
import 'noir_icons.dart';
import 'noir_library.dart';
import 'noir_strings.dart';
import 'noir_style.dart';
import 'noir_widgets.dart';

class NoirSearch extends StatefulWidget {
  final String? initialQuery;
  const NoirSearch({super.key, this.initialQuery});

  @override
  State<NoirSearch> createState() => _NoirSearchState();
}

class _NoirSearchState extends State<NoirSearch> with RemoteTrackActionsMixin<NoirSearch>, SearchFlowMixin<NoirSearch> {
  @override
  String? get initialSearchQuery => widget.initialQuery;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    syncLibrary();
    final local = searchScope == SearchScope.local;
    return Scaffold(
      backgroundColor: NoirColors.ground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, kNoirGutter, 0),
                child: Row(children: [
                  NoirRound(NoirGlyph.previous,
                      key: const Key('search_back_button'),
                      label: l10n.commonBack,
                      onTap: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      key: const Key('search_field'),
                      controller: searchController,
                      autofocus: widget.initialQuery == null,
                      textInputAction: TextInputAction.search,
                      onChanged: onSearchChanged,
                      style: noirSans(15),
                      decoration: noirField(
                        local ? l10n.searchLocalHint : l10n.searchYoutubeHint,
                        prefix: const NoirIcon(NoirGlyph.search, size: 19, color: NoirColors.soft),
                        suffix: searchController.text.isEmpty
                            ? null
                            : NoirIconButton(NoirGlyph.close, size: 17, label: NoirStrings.clear.of(context), onTap: () {
                                searchController.clear();
                                onSearchChanged('');
                              }),
                      ),
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(kNoirGutter, 14, kNoirGutter, 4),
                child: GuideTarget(
                  GuideTargetId.searchScope,
                  child: NoirSegments<SearchScope>(
                    items: {SearchScope.local: l10n.searchLocalTab, SearchScope.youtube: l10n.searchInternetTab},
                    value: searchScope,
                    onChanged: switchSearchScope,
                  ),
                ),
              ),
              if (!local)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: kNoirGutter),
                  child: Row(children: [
                    for (final (kind, label) in [
                      (SearchKind.songs, l10n.searchKindSongs),
                      (SearchKind.playlists, l10n.searchKindPlaylists),
                      (SearchKind.albums, l10n.searchKindAlbums),
                      (SearchKind.artists, l10n.searchKindArtists),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: NoirChip(
                            key: Key('search_kind_${kind.name}'),
                            label: label,
                            selected: searchKind == kind,
                            onTap: () => switchSearchKind(kind)),
                      ),
                  ]),
                ),
              Expanded(child: local ? _local(l10n) : _internet(l10n)),
              const NoirRouteMini(),
            ]),
          ),
        ),
      ),
    );
  }

  static const _pad = EdgeInsets.fromLTRB(kNoirGutter, 6, kNoirGutter - 6, 20);

  Widget _local(AppLocalizations l10n) {
    if (libraryLoading) return const Center(child: CircularProgressIndicator());
    if (searchQuery.isEmpty) return NoirEmpty(title: l10n.searchLocalEmptyTitle, body: l10n.searchLocalEmptySubtitle);
    final results = localMatches();
    if (results.isEmpty) return _none(l10n);
    return ListView.builder(
      padding: _pad,
      itemCount: results.length,
      itemBuilder: (context, i) => NoirSongRow(song: results[i], onTap: () => playLocalResult(results[i], results)),
    );
  }

  Widget _none(AppLocalizations l10n) =>
      NoirEmpty(title: l10n.playlistNoResultsTitle, body: l10n.searchNoResultsSubtitle(searchQuery));

  Widget _internet(AppLocalizations l10n) {
    if (searchQuery.isEmpty) {
      return NoirEmpty(title: l10n.searchYoutubeEmptyTitle, body: l10n.searchYoutubeEmptySubtitle);
    }
    final songs = searchKind == SearchKind.songs;
    final empty = songs ? youtubeResults.isEmpty : exploreResults.isEmpty;
    if (youtubeLoading && empty) return const Center(child: CircularProgressIndicator());
    if (youtubeError != null) return NoirEmpty(title: l10n.searchFailedTitle, body: youtubeError!);
    if (empty) return _none(l10n);
    if (songs) {
      return ListView.builder(
        padding: _pad,
        itemCount: youtubeResults.length,
        itemBuilder: (context, i) {
          final track = youtubeResults[i];
          return NoirRow(
            key: ValueKey(track.id),
            leading: NoirCover(url: track.thumbnailUrl, seed: track.id, size: 46, radius: 9),
            title: track.title,
            subtitle: track.artist,
            time: track.durationSeconds > 0 ? noirClock(Duration(seconds: track.durationSeconds)) : null,
            onTap: streamingSupported ? () => listenRemoteTrack(track) : () => downloadRemoteTrack(track),
            trailing: [
              if (streamingTrackId == track.id)
                const SizedBox.square(
                    dimension: 44,
                    child: Padding(padding: EdgeInsets.all(13), child: CircularProgressIndicator(strokeWidth: 2)))
              else
                NoirIconButton(NoirGlyph.download,
                    size: 20,
                    color: NoirColors.soft,
                    label: l10n.searchListenDownloadAction,
                    onTap: () => downloadRemoteTrack(track)),
            ],
          );
        },
      );
    }
    final r = exploreResults;
    final source = context.read<DownloadSource>();
    void open(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    return ListView(padding: _pad, children: [
      for (final p in r.playlists)
        _result(p.playlistId, p.title, p.subtitle, p.thumbnailUrl,
            () => open(ExploreCollectionScreen(
                title: p.title, thumbnailUrl: p.thumbnailUrl, loader: () => source.explorePlaylist(p.playlistId)))),
      for (final a in r.albums)
        _result(a.browseId, a.title, [a.artist, a.year].where((s) => s.isNotEmpty).join(' · '), a.thumbnailUrl,
            () => open(ExploreCollectionScreen(
                title: a.title,
                subtitle: a.artist,
                thumbnailUrl: a.thumbnailUrl,
                loader: () => source.exploreAlbum(a.browseId)))),
      for (final h in r.artists)
        _result(h.channelId, h.name, h.subscribers, h.thumbnailUrl,
            () => Navigator.of(context).push(ExploreArtistScreen.route(
                name: h.name,
                channelId: h.channelId,
                thumbnailUrl: h.thumbnailUrl,
                loader: () => source.exploreArtist(h.channelId))),
            round: true),
    ]);
  }

  Widget _result(String id, String title, String subtitle, String url, VoidCallback onTap, {bool round = false}) =>
      NoirRow(
        key: ValueKey(id),
        leading: NoirCover(url: url, seed: id, size: 52, radius: round ? 26 : 10),
        title: title,
        subtitle: subtitle,
        onTap: onTap,
        trailing: const [NoirIcon(NoirGlyph.next, size: 16, color: NoirColors.faint)],
      );
}
