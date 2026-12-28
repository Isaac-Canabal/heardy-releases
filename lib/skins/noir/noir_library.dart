import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/playlist.dart';
import '../../models/song.dart';
import '../../providers/music_provider.dart';
import '../../screens/heardy_mixer_screen.dart';
import '../../screens/mixes_screen.dart';
import '../../screens/smart_lists_screen.dart';
import '../../services/audio_player_handler.dart';
import '../../services/database_helper.dart';
import '../../services/playlist_filter_logic.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/desktop_shell_scope.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/playlist_actions.dart';
import '../skin_page.dart';
import '../skin_strings.dart';
import 'noir_art.dart';
import 'noir_icons.dart';
import 'noir_player.dart';
import 'noir_shell.dart';
import 'noir_strings.dart';
import 'noir_style.dart';
import 'noir_summary.dart';
import 'noir_widgets.dart';

enum _LibraryTab { playlists, artists, mixes }

typedef NoirArtist = ({String name, List<Song> songs});

/// Artistas de la biblioteca en orden alfabético, con sus canciones. «Ana» y
/// «ana » son la misma persona.
List<NoirArtist> noirArtists(Iterable<Song> songs, String unknown) {
  final groups = <String, NoirArtist>{};
  for (final song in songs) {
    if (song.missing) continue;
    final name = song.artist.trim().isEmpty ? unknown : song.artist.trim();
    (groups[name.toLowerCase()] ??= (name: name, songs: [])).songs.add(song);
  }
  final keys = groups.keys.toList()..sort();
  return [for (final k in keys) groups[k]!];
}

class NoirLibrary extends StatefulWidget {
  const NoirLibrary({super.key});

  @override
  State<NoirLibrary> createState() => _NoirLibraryState();
}

class _NoirLibraryState extends State<NoirLibrary> {
  final _search = TextEditingController();
  _LibraryTab _tab = _LibraryTab.playlists;
  PlaylistKindFilter _kind = PlaylistKindFilter.all;
  bool _searching = false;
  List<Song>? _songs;
  int? _version;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String get _query => _search.text.trim().toLowerCase();

  Future<void> _loadSongs(int version) async {
    _version = version;
    try {
      final songs = await DatabaseHelper.instance.getSongs();
      if (mounted) setState(() => _songs = songs);
    } catch (e) {
      print('Noir: no se pudieron leer los artistas (${e.runtimeType})');
      if (mounted) setState(() => _songs ??= const []);
    }
  }

  void _toggleSearch() => setState(() {
        _searching = !_searching;
        if (!_searching) _search.clear();
      });

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final l10n = AppLocalizations.of(context)!;
    final shell = SkinShellScope.of(context);
    if (_tab == _LibraryTab.artists && _version != music.librarySongsVersion) _loadSongs(music.librarySongsVersion);
    return NoirBackdrop(
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 620;
          final gutter = wide ? 32.0 : kNoirGutter;
          return CustomScrollView(slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(gutter, wide ? 26 : 22, gutter - 3, 0),
              sliver: SliverToBoxAdapter(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: NoirHeadline(
                          wide ? NoirStrings.yours.of(context).replaceAll('\n', ' ') : NoirStrings.yours.of(context),
                          NoirStrings.playlistsWord.of(context)),
                    ),
                    NoirRound(_searching ? NoirGlyph.close : NoirGlyph.search,
                        label: _searching ? NoirStrings.clear.of(context) : NoirStrings.searchPlaylists.of(context),
                        onTap: _toggleSearch),
                    const SizedBox(width: 4),
                    GuideTarget(
                      GuideTargetId.newPlaylist,
                      child: GuideTarget(
                        GuideTargetId.skin4,
                        child: NoirRound(NoirGlyph.plus,
                            key: const Key('home_new_playlist'),
                            filled: true,
                            label: l10n.homeNewPlaylistTitle,
                            onTap: () => createPlaylistFlow(context)),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 9),
                  Text(
                      wide
                          ? NoirStrings.libraryBody.of(context).replaceAll('\n', ' ')
                          : NoirStrings.libraryBody.of(context),
                      style: noirSans(15, color: NoirColors.soft, height: 1.27)),
                  const SizedBox(height: 12),
                  GuideTarget(GuideTargetId.skin3, child: _tabs(context, shell)),
                  if (_searching)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: TextField(
                        controller: _search,
                        autofocus: true,
                        onChanged: (_) => setState(() {}),
                        style: noirSans(14),
                        decoration: noirField(
                            _tab == _LibraryTab.artists
                                ? NoirStrings.searchHint.of(context)
                                : l10n.homeSearchHint,
                            prefix: const NoirIcon(NoirGlyph.search, size: 19, color: NoirColors.soft)),
                      ),
                    ),
                  const SizedBox(height: 8),
                ]),
              ),
            ),
            ...switch (_tab) {
              _LibraryTab.playlists => _playlists(context, music, l10n, gutter, box.maxWidth),
              _LibraryTab.artists => _artists(context, l10n, gutter),
              _LibraryTab.mixes => [_mixes(context, shell, gutter)],
            },
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ]);
        }),
      ),
    );
  }

  Widget _tabs(BuildContext context, SkinShell shell) {
    final inbox = shell.badgeOf(SkinPage.inbox);
    return DecoratedBox(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x1FFFFFFF)))),
      child: Row(children: [
        for (final (label, on, tap, count) in [
          (NoirStrings.playlists, _tab == _LibraryTab.playlists, () => setState(() => _tab = _LibraryTab.playlists), 0),
          (NoirStrings.artists, _tab == _LibraryTab.artists, () => setState(() => _tab = _LibraryTab.artists), 0),
          (NoirStrings.mixes, _tab == _LibraryTab.mixes, () => setState(() => _tab = _LibraryTab.mixes), 0),
          (NoirStrings.inbox, false, () => shell.selectPage(SkinPage.inbox), inbox),
        ])
          Expanded(
            child: NoirPress(
              onTap: tap,
              selected: on,
              label: count > 0 ? '${label.of(context)}, $count' : label.of(context),
              scale: false,
              child: Container(
                constraints: const BoxConstraints(minHeight: 46),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    border: Border(
                        bottom: BorderSide(width: 2, color: on ? AppTheme.primaryLight : Colors.transparent))),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: Text(label.of(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                        style: noirSans(13.5,
                            color: on ? AppColors.onSurface : NoirColors.soft,
                            weight: on ? FontWeight.w500 : FontWeight.w400)),
                  ),
                  if (count > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 5),
                      child: Text(count > 99 ? '99+' : '$count',
                          textScaler: TextScaler.noScaling,
                          style: noirSans(11, color: AppTheme.primaryLight, weight: FontWeight.w600)),
                    ),
                ]),
              ),
            ),
          ),
      ]),
    );
  }

  List<Widget> _playlists(
      BuildContext context, MusicProvider music, AppLocalizations l10n, double gutter, double width) {
    final hasOnline = music.playlists.any((p) => p.isOnline);
    final shown = filterHomePlaylists(music.playlists, hasOnline ? _kind : PlaylistKindFilter.all, _query);
    final columns = ((width - gutter * 2) / 210).floor().clamp(2, 6);
    return [
      if (hasOnline)
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 4),
          sliver: SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final (kind, label) in [
                  (PlaylistKindFilter.all, l10n.homeFilterAll),
                  (PlaylistKindFilter.downloaded, l10n.homeFilterDownloaded),
                  (PlaylistKindFilter.notDownloaded, l10n.homeFilterNotDownloaded),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: NoirChip(
                        key: Key('home_filter_${kind.name}'),
                        label: label,
                        selected: _kind == kind,
                        onTap: () => setState(() => _kind = kind)),
                  ),
              ]),
            ),
          ),
        ),
      if (shown.isEmpty)
        SliverToBoxAdapter(
          child: GuideTarget(
            GuideTargetId.playlistList,
            child: NoirEmpty(
              title: music.playlists.isEmpty ? l10n.homeEmptyTitle : l10n.homeFilterNoMatches,
              body: music.playlists.isEmpty ? l10n.homeEmptyBody : '',
              action: music.playlists.isEmpty
                  ? NoirButton(l10n.homeNewPlaylistTitle,
                      glyph: NoirGlyph.plus, onTap: () => createPlaylistFlow(context))
                  : null,
            ),
          ),
        )
      else
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter - 3, 8, gutter - 3, 0),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 11,
              mainAxisSpacing: 11,
              mainAxisExtent: 116 + MediaQuery.textScalerOf(context).scale(26.5) * 1.32 + 13,
            ),
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final card = NoirPlaylistCard(key: ValueKey(shown[i].id), playlist: shown[i]);
              return i == 0 ? GuideTarget(GuideTargetId.playlistList, child: card) : card;
            },
          ),
        ),
    ];
  }

  List<Widget> _artists(BuildContext context, AppLocalizations l10n, double gutter) {
    final songs = _songs;
    if (songs == null) {
      return const [
        SliverToBoxAdapter(
            child: Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())))
      ];
    }
    final artists = [
      for (final a in noirArtists(songs, l10n.commonUnknownArtist))
        if (a.name.toLowerCase().contains(_query)) a
    ];
    if (artists.isEmpty) {
      return [
        SliverToBoxAdapter(
            child: NoirEmpty(
                title: _query.isEmpty ? NoirStrings.noArtists.of(context) : l10n.homeFilterNoMatches,
                body: _query.isEmpty ? NoirStrings.noArtistsBody.of(context) : ''))
      ];
    }
    return [
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        sliver: SliverList.builder(
          itemCount: artists.length,
          itemBuilder: (context, i) {
            final a = artists[i];
            final cover = a.songs.where((s) => s.artPath.isNotEmpty).firstOrNull;
            return NoirRow(
              leading: ClipOval(child: NoirCover(path: cover?.artPath, seed: a.name, size: 48)),
              title: a.name,
              subtitle: a.songs.length == 1
                  ? NoirStrings.artistSong.of(context)
                  : NoirStrings.artistSongs.of(context, {'n': a.songs.length}),
              trailing: const [NoirIcon(NoirGlyph.next, size: 16, color: NoirColors.faint)],
              onTap: () => noirPush(context, () => NoirArtistSongs(artist: a)),
            );
          },
        ),
      ),
    ];
  }

  Widget _mixes(BuildContext context, SkinShell shell, double gutter) => SliverPadding(
        padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 0),
        sliver: SliverList.list(children: [
          _Door('ventana', NoirStrings.openMixer, NoirStrings.openMixerBody,
              () => shell.push(HeardyMixerScreen.route())),
          _Door('humo', NoirStrings.openMixes, NoirStrings.openMixesBody, () => shell.push(MixesScreen.route())),
          _Door('creciente', NoirStrings.smartLists, NoirStrings.smartListsBody,
              () => noirPush(context, () => const SmartListsScreen())),
        ]),
      );
}

/// Entrada ilustrada a otra pantalla.
class _Door extends StatelessWidget {
  final String art;
  final SkinText title;
  final SkinText body;
  final VoidCallback onTap;
  const _Door(this.art, this.title, this.body, this.onTap);

  @override
  Widget build(BuildContext context) {
    final name = title.of(context);
    final text = body.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: NoirPress(
        onTap: onTap,
        label: '$name. $text',
        radius: BorderRadius.circular(15),
        child: Container(
          constraints: const BoxConstraints(minHeight: 108),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
              color: NoirColors.card,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0x17FFFFFF))),
          child: Stack(alignment: Alignment.centerLeft, children: [
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 190,
              child: Stack(fit: StackFit.expand, children: [
                NoirArt(art, cacheWidth: 480),
                const NoirFade(
                    from: Alignment.centerRight, to: Alignment.centerLeft, color: NoirColors.card, stops: [.2, 1]),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 90, 14),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: noirSerif(23, height: 1.1)),
                const SizedBox(height: 6),
                Text(text, style: noirSans(13, color: const Color(0xFFC4B7B7), height: 1.3)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class NoirPlaylistCard extends StatelessWidget {
  final Playlist playlist;
  const NoirPlaylistCard({super.key, required this.playlist});

  void _menu(BuildContext context, bool playable) {
    final l10n = AppLocalizations.of(context)!;
    showNoirMenu(context, title: playlist.name, items: [
      if (playable)
        NoirMenuItem(NoirGlyph.play, NoirStrings.playShort.of(context), () => playWholePlaylist(context, playlist)),
      NoirMenuItem(NoirGlyph.edit, l10n.commonRename, () => showRenamePlaylist(context, playlist)),
      NoirMenuItem(NoirGlyph.trash, l10n.commonDelete, () => confirmDeletePlaylist(context, playlist), danger: true),
    ]);
  }

  @override
  Widget build(BuildContext context) => NoirSummary(
        playlistId: playlist.id,
        builder: (context, summary) {
          final playable = (summary?.songCount ?? 0) > 0;
          final info = noirSummaryText(context, summary);
          return Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
                color: NoirColors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0x17FFFFFF))),
            child: Stack(children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 121,
                child: ExcludeSemantics(
                  child: Stack(fit: StackFit.expand, children: [
                    NoirCover(
                        path: summary?.coverArtPath, url: summary?.thumbnailUrl, seed: playlist.id, decode: 240),
                    const NoirFade(color: NoirColors.card, stops: [.62, 1]),
                  ]),
                ),
              ),
              Positioned.fill(
                child: NoirPress(
                  key: Key('noir_playlist_${playlist.id}'),
                  onTap: () => SkinShellScope.of(context).openPlaylist(playlist.id),
                  onLongPress: () => _menu(context, playable),
                  onSecondaryTapUp: (_) => _menu(context, playable),
                  scale: false,
                  label: '${playlist.name}, $info',
                  child: const SizedBox.expand(),
                ),
              ),
              Positioned(
                left: 12,
                right: 40,
                top: 116,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(playlist.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: noirSans(14, height: 1.3, weight: FontWeight.w500)),
                      Row(children: [
                        if (playlist.isOnline) ...[
                          NoirIcon(NoirGlyph.link, size: 13, color: AppTheme.primaryLight),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(info,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: noirSans(12.5, height: 1.3, color: NoirColors.faint)),
                        ),
                      ]),
                    ]),
                  ),
                ),
              ),
              if (playable)
                Positioned(
                  right: 2,
                  top: 70,
                  child: NoirRingPlay(
                      label: NoirStrings.play.of(context, {'name': playlist.name}),
                      onTap: () => playWholePlaylist(context, playlist)),
                ),
              Positioned(
                right: 0,
                top: 113,
                child: NoirIconButton(NoirGlyph.dotsVertical,
                    size: 19,
                    color: NoirColors.soft,
                    label: NoirStrings.options.of(context, {'name': playlist.name}),
                    onTap: () => _menu(context, playable)),
              ),
            ]),
          );
        },
      );
}

/// Las canciones de un artista de la biblioteca.
class NoirArtistSongs extends StatelessWidget {
  final NoirArtist artist;
  const NoirArtistSongs({super.key, required this.artist});

  Future<void> _play(BuildContext context, List<Song> songs, Song song) async {
    DesktopShellScope.maybeOf(context)?.openNowPlaying();
    await context
        .read<MusicProvider>()
        .playSearchResults(songs, song, context.read<AudioPlayerHandler>(), artist.name);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: NoirColors.ground,
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(kNoirGutter, 8, kNoirGutter, 24),
                    itemCount: artist.songs.length + 1,
                    itemBuilder: (context, i) {
                      if (i > 0) {
                        final song = artist.songs[i - 1];
                        return NoirSongRow(song: song, onTap: () => _play(context, artist.songs, song));
                      }
                      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        NoirRound(NoirGlyph.previous,
                            label: AppLocalizations.of(context)!.commonBack, onTap: () => Navigator.pop(context)),
                        const SizedBox(height: 14),
                        Text(artist.name, maxLines: 3, overflow: TextOverflow.ellipsis, style: noirSerif(38)),
                        const SizedBox(height: 14),
                        Wrap(spacing: 10, runSpacing: 10, children: [
                          NoirButton(NoirStrings.playShort.of(context),
                              glyph: NoirGlyph.play, onTap: () => _play(context, artist.songs, artist.songs.first)),
                          NoirButton(NoirStrings.shuffle.of(context), glyph: NoirGlyph.shuffle, filled: false, onTap: () {
                            final mixed = [...artist.songs]..shuffle();
                            _play(context, mixed, mixed.first);
                          }),
                        ]),
                        const SizedBox(height: 14),
                      ]);
                    },
                  ),
                ),
              ),
            ),
            const NoirRouteMini(),
          ]),
        ),
      );
}

/// Mini reproductor al pie de una ruta empujada en el móvil.
class NoirRouteMini extends StatelessWidget {
  const NoirRouteMini({super.key});

  @override
  Widget build(BuildContext context) => DesktopShellScope.maybeOf(context) != null ||
          MediaQuery.viewInsetsOf(context).bottom > 0
      ? const SizedBox.shrink()
      : const NoirMiniPlayer();
}
