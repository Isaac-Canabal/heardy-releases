import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/playlist.dart';
import '../../models/song.dart';
import '../../providers/music_provider.dart';
import '../../screens/logic/playlist_detail_mixin.dart';
import '../../services/audio_player_handler.dart';
import '../../services/playlist_queue_logic.dart';
import '../../widgets/playlist_actions.dart';
import '../../widgets/rematch_review_sheet.dart';
import '../../widgets/transition_playlist_entry.dart';
import '../skin_page.dart';
import 'sumi_home.dart';
import 'sumi_look.dart';
import 'sumi_parts.dart';
import 'sumi_playback.dart';
import 'sumi_print.dart';
import 'sumi_print_sheet.dart';
import 'sumi_shell.dart';
import 'sumi_strings.dart';

class SumiPlaylist extends StatefulWidget {
  final String playlistId;
  const SumiPlaylist({super.key, required this.playlistId});
  @override
  State<SumiPlaylist> createState() => _SumiPlaylistState();
}

class _SumiPlaylistState extends State<SumiPlaylist> with PlaylistDetailMixin {
  @override
  String get playlistId => widget.playlistId;

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final look = SumiLook.of(context), paper = look.paper;
    final l10n = AppLocalizations.of(context)!;
    final playlist = music.playlists.where((p) => p.id == playlistId).firstOrNull;
    if (playlist == null) {
      return Scaffold(
        backgroundColor: paper.paper,
        body: SafeArea(
          child: Column(children: [
            SumiHead(l10n.playlistGoneTitle),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: SumiEmpty(title: l10n.playlistGoneTitle, body: l10n.playlistGoneBody),
                ),
              ),
            ),
          ]),
        ),
      );
    }

    final loaded = music.currentPlaylistId == playlistId;
    final all = loaded ? music.currentPlaylistSongs : const <Song>[];
    final ordered = orderedSongs(all);
    final shown = filterSongsByQuery(ordered, songQuery);
    if (rematchMode) return _rematch(l10n, paper, all, shown);

    final art = look.artworkOf(playlist.id);
    final desktop = SkinShellScope.maybeOf(context)?.isDesktop ?? false;
    return Scaffold(
      backgroundColor: paper.paper,
      body: Column(children: [
        Expanded(
          child: SumiPaperBox(
            color: paper.paper,
            child: SumiBook(
              plateColor: paper.of(art.earth).field,
              plate: (context, {required open}) => _plate(playlist, art, look, all, open),
              slivers: (context, {required open}) => [
                if (!open) SliverToBoxAdapter(child: _action(playlist, all, paper.text, paper.paper, paper.text2)),
                if (all.length >= 2 && !isReordering)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(8, open ? 16 : 0, 8, 0),
                      child: PlaylistTransitionsEntry(playlistId: playlist.id, playlistName: playlist.name, songs: all),
                    ),
                  ),
                if (all.length > 6)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(sumiGutter, 4, sumiGutter, 8),
                      child: SumiField(
                        controller: songSearchController,
                        hint: l10n.playlistSearchHint,
                        trailing: songQuery.isEmpty
                            ? null
                            : SumiTool(SumiGlyph.cerrar,
                                label: SumiStrings.clear.of(context),
                                color: paper.text,
                                size: 18,
                                onTap: songSearchController.clear),
                      ),
                    ),
                  ),
                if (isReordering)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(sumiGutter, 6, sumiGutter, 10),
                      child: SumiButton(l10n.playlistFinishEditing,
                          filled: true, onTap: () => setState(() => isReordering = false)),
                    ),
                  ),
                if (!loaded)
                  const SliverToBoxAdapter(child: SumiLoading())
                else if (all.isEmpty)
                  SliverToBoxAdapter(
                    child: SumiEmpty(title: l10n.playlistEmptyTitle, body: l10n.playlistEmptyBody, earth: art.earth),
                  )
                else if (shown.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(l10n.playlistNoResultsBody(songQuery),
                          textAlign: TextAlign.center, style: sumiText(17, paper.text2)),
                    ),
                  )
                else
                  _songs(playlist, music, ordered, shown),
              ],
            ),
          ),
        ),
        if (!desktop) SafeArea(top: false, child: const SumiMiniPlayer()),
      ]),
    );
  }

  Widget _songs(Playlist playlist, MusicProvider music, List<Song> ordered, List<Song> shown) {
    final l10n = AppLocalizations.of(context)!;
    final paper = SumiLook.of(context).paper;
    final handler = context.read<AudioPlayerHandler>();
    const padding = EdgeInsets.fromLTRB(12, 0, 8, 0);
    if (isReordering) {
      return SliverPadding(
        padding: padding,
        sliver: SliverReorderableList(
          itemCount: shown.length,
          // La pantalla compartida usa el mismo índice, sin corregir.
          // ignore: deprecated_member_use
          onReorder: (from, to) => reorderVisible(shown, from, to),
          proxyDecorator: (child, _, _) => Material(color: Color.lerp(paper.paper, paper.line, .6), child: child),
          itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
            key: ValueKey(shown[i].id),
            index: i,
            child: SumiSongRow(
              title: shown[i].title,
              artist: shown[i].artist,
              trailing: ReorderableDragStartListener(
                index: i,
                child: SizedBox.square(dimension: 48, child: Icon(Icons.drag_handle, color: paper.text)),
              ),
            ),
          ),
        ),
      );
    }
    return SumiNowItem(
      builder: (context, _, item) => SliverPadding(
        padding: padding,
        sliver: SliverList.builder(
          itemCount: shown.length,
          itemBuilder: (context, i) {
            final song = shown[i];
            Widget swipe(Alignment at, IconData icon, Color color) => Container(
                  color: color,
                  alignment: at,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Icon(icon, color: sumiCut),
                );
            return Dismissible(
              key: ValueKey(song.id),
              background: swipe(Alignment.centerLeft, Icons.queue_music_rounded, const Color(0xFF33491F)),
              secondaryBackground: swipe(Alignment.centerRight, Icons.playlist_remove_rounded, const Color(0xFF85200F)),
              confirmDismiss: (direction) async {
                if (direction != DismissDirection.startToEnd) return true;
                await playNext(song, playlist.name);
                return false;
              },
              onDismissed: (_) => removeSongWithUndo(song),
              child: SumiSongRow(
                title: song.title,
                artist: song.artist.isEmpty ? l10n.commonUnknownArtist : song.artist,
                time: song.duration > 0 ? sumiTime(song.duration) : null,
                current: item?.id == song.id,
                cover: (path: song.artPath, url: null),
                onTap: () => playSong(handler, ordered, song, playlist.name),
                onMore: () => showSongActions(context, handler, music, song),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _action(Playlist playlist, List<Song> songs, Color ink, Color paper, Color second) {
    final total = songs.fold(0, (sum, s) => sum + s.duration);
    return Padding(
      padding: const EdgeInsets.fromLTRB(sumiGutter, 16, sumiGutter, 10),
      child: Row(children: [
        Expanded(
          child: Text(
            songs.isEmpty ? sumiSongCount(context, 0) : '${sumiSongCount(context, songs.length)}, ${sumiSpan(total)}',
            style: sumiText(16, second),
          ),
        ),
        SumiNowItem(builder: (context, _, item) {
          if (item != null && sumiPlaylistOf(item) == playlist.id) return SumiPlayButton(color: ink, onColor: paper);
          return SumiRound(SumiGlyph.play,
              key: const Key('sumi_play_list'),
              label: SumiStrings.playList.of(context, {'name': playlist.name}),
              color: ink,
              onColor: paper,
              onTap: songs.isEmpty ? null : () => playWholePlaylist(context, playlist));
        }),
      ]),
    );
  }

  Widget _tools(Playlist playlist, List<Song> songs) {
    final l10n = AppLocalizations.of(context)!;
    final synced = (playlist.originalUrl ?? '').isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(children: [
        SumiTool(SumiGlyph.atras,
            label: l10n.commonBack, color: sumiInk, onTap: () => Navigator.of(context).maybePop()),
        const Spacer(),
        if (synced)
          Tooltip(
            message: l10n.playlistUpdateFromYoutube,
            child: SumiTap(
              onTap: isUpdatingFromYoutube ? null : () => updateFromYoutube(playlist),
              child: SizedBox.square(
                dimension: 48,
                child: Center(
                  child: isUpdatingFromYoutube
                      ? const SizedBox.square(
                          dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: sumiInk))
                      : const Icon(Icons.sync_rounded, color: sumiInk),
                ),
              ),
            ),
          ),
        SumiTool(SumiGlyph.brocha,
            key: const Key('sumi_change_print'),
            label: SumiStrings.changePrint.of(context),
            color: sumiInk,
            onTap: () => showSumiPrintSheet(context, playlist)),
        SumiTool(SumiGlyph.mas,
            key: const Key('sumi_list_options'),
            label: SumiStrings.listOptions.of(context),
            color: sumiInk,
            onTap: () => _options(playlist, songs)),
      ]),
    );
  }

  Future<void> _options(Playlist playlist, List<Song> songs) {
    final l10n = AppLocalizations.of(context)!;
    final sorts = {
      'manual': l10n.playlistSortImportOrder,
      'artist': l10n.playlistSortArtist,
      'title': l10n.playlistSortTitle,
      'duration': l10n.playlistSortDuration,
    };
    return showSumiPlaylistActions(context, playlist, extra: [
      if (songs.isNotEmpty) ...[
        SumiLine(SumiStrings.sort.of(context), note: sorts[sortBy], glyph: SumiGlyph.indice, onTap: () {
          Navigator.pop(context);
          showSumiSheet<void>(context,
              title: SumiStrings.sort.of(context),
              builder: (sheet) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final entry in sorts.entries)
                      SumiLine(entry.value,
                          trailing: sortBy == entry.key ? const SumiIcon(SumiGlyph.hecho, size: 20) : null,
                          onTap: () {
                            Navigator.pop(sheet);
                            setState(() => sortBy = entry.key);
                          }),
                  ]));
        }),
        SumiLine(l10n.playlistModifyOrder, glyph: SumiGlyph.cola, onTap: () {
          Navigator.pop(context);
          setState(() {
            isReordering = true;
            sortBy = 'manual';
          });
        }),
        SumiLine(l10n.rematchTooltip, key: const Key('rematch_button'), glyph: SumiGlyph.lupa, onTap: () {
          Navigator.pop(context);
          setState(() {
            rematchMode = true;
            isReordering = false;
            rematchSelected.clear();
          });
        }),
      ],
    ]);
  }

  Widget _plate(Playlist playlist, SumiArtwork art, SumiLook look, List<Song> songs, bool open) {
    final vertical = look.showsVertical(playlist.name);
    final title = Padding(
      padding: const EdgeInsets.fromLTRB(sumiGutter, 0, sumiGutter, 0),
      child: Semantics(
        header: true,
        child: Text(playlist.name,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: sumiTitle(playlist.name.length > 26 ? 25 : 30, sumiInk)),
      ),
    );
    final canvas = LayoutBuilder(
      builder: (context, box) => Stack(children: [
        Positioned.fill(
          child: SumiPrint(
            print: art.motif.name,
            earth: art.earth,
            look: look,
            alignment: open ? Alignment.bottomCenter : Alignment.bottomRight,
            inset: open
                ? const EdgeInsets.fromLTRB(16, 0, 4, 0)
                : EdgeInsets.only(left: vertical ? 40 : 0, right: vertical ? -20 : 4, bottom: -30),
          ),
        ),
        if (vertical)
          Positioned(
            left: sumiGutter,
            top: open ? 18 : 6,
            child: SumiVertical(playlist.name, size: 29, maxHeight: box.maxHeight * (open ? .7 : .84)),
          ),
      ]),
    );
    if (open) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _tools(playlist, songs),
        if (!vertical) title,
        Expanded(child: canvas),
        _action(playlist, songs, sumiInk, sumiCut, sumiInk),
      ]);
    }
    return SumiPaperBox(
      color: look.paper.of(art.earth).field,
      child: Padding(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _tools(playlist, songs),
          if (!vertical) title,
          ClipRect(child: SizedBox(height: 300, child: canvas)),
        ]),
      ),
    );
  }

  Widget _rematch(AppLocalizations l10n, SumiPaper paper, List<Song> all, List<Song> shown) => Scaffold(
        backgroundColor: paper.paper,
        bottomNavigationBar: RematchSelectionBar(
          selectedCount: rematchSelected.length,
          totalCount: shown.length,
          onToggleAll: () => setState(() {
            final ids = shown.map((s) => s.id);
            ids.every(rematchSelected.contains) ? rematchSelected.removeAll(ids) : rematchSelected.addAll(ids);
          }),
          onConfirm: () => runRematch(all),
          onCancel: exitRematchMode,
        ),
        body: SafeArea(
          child: Column(children: [
            SumiHead(l10n.rematchSelectedCount(rematchSelected.length), onBack: exitRematchMode),
            Expanded(
              child: RematchSelectionList(
                songs: shown,
                selected: rematchSelected,
                onToggle: (id) => setState(() {
                  if (!rematchSelected.add(id)) rematchSelected.remove(id);
                }),
              ),
            ),
          ]),
        ),
      );
}
