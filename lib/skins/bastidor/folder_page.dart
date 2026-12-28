import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/playlist.dart';
import '../../models/song.dart';
import '../../providers/music_provider.dart';
import '../../providers/playlist_transitions_provider.dart';
import '../../screens/logic/playlist_detail_mixin.dart';
import '../../services/audio_player_handler.dart';
import '../../services/playlist_queue_logic.dart';
import '../../widgets/playlist_actions.dart';
import '../../widgets/rematch_review_sheet.dart';
import '../../widgets/transition_playlist_entry.dart';
import 'bastidor_strings.dart';
import 'rack_folder.dart';
import 'rack_gauges.dart';
import 'rack_kit.dart';
import 'rack_look.dart';
import 'rack_now.dart';

/// Una carpeta abierta.
class FolderPage extends StatefulWidget {
  final String playlistId;
  const FolderPage({super.key, required this.playlistId});

  @override
  State<FolderPage> createState() => _FolderPageState();
}

class _FolderPageState extends State<FolderPage> with PlaylistDetailMixin {
  @override
  String get playlistId => widget.playlistId;

  bool _searching = false;

  void _startRematch() => setState(() {
        rematchMode = true;
        isReordering = false;
        rematchSelected.clear();
      });

  Future<void> _menu(BuildContext context, Playlist playlist, List<Song> songs) async {
    final l10n = AppLocalizations.of(context)!;
    final action = await showRackMenu<String>(
      context,
      [
        if (songs.length > 1) ...[
          ('manual', Icons.list_sharp, l10n.playlistSortImportOrder),
          ('title', Icons.sort_by_alpha_sharp, l10n.playlistSortTitle),
          ('artist', Icons.person_sharp, l10n.playlistSortArtist),
          ('duration', Icons.timer_sharp, l10n.playlistSortDuration),
          ('order', Icons.swap_vert_sharp, l10n.playlistModifyOrder),
        ],
        if (songs.isNotEmpty) ('rematch', Icons.manage_search_sharp, l10n.rematchTooltip),
        if ((playlist.originalUrl ?? '').isNotEmpty && !isUpdatingFromYoutube)
          ('update', Icons.sync_sharp, l10n.playlistUpdateFromYoutube),
        ('rename', Icons.edit_sharp, l10n.commonRename),
        ('delete', Icons.delete_outline_sharp, l10n.commonDelete),
      ],
      selected: sortBy,
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'order':
        setState(() {
          isReordering = true;
          sortBy = 'manual';
        });
      case 'rematch':
        _startRematch();
      case 'update':
        updateFromYoutube(playlist);
      case 'rename':
        showRenamePlaylist(this.context, playlist);
      case 'delete':
        await confirmDeletePlaylist(this.context, playlist);
      default:
        setState(() => sortBy = action);
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final p = look.paint;
    final l10n = AppLocalizations.of(context)!;
    final music = context.watch<MusicProvider>();
    final handler = context.read<AudioPlayerHandler>();
    final playlist = music.playlists.where((e) => e.id == widget.playlistId).firstOrNull;
    if (playlist == null) {
      return RackScaffold(
        title: l10n.playlistGoneTitle,
        body: Padding(
          padding: EdgeInsets.all(look.margin),
          child: Align(
            alignment: Alignment.topCenter,
            child: RackNotice(icon: Icons.folder_off_sharp, title: l10n.playlistGoneTitle, body: l10n.playlistGoneBody),
          ),
        ),
      );
    }
    final all = music.currentPlaylistSongs;
    final ordered = orderedSongs(all);
    final songs = filterSongsByQuery(ordered, songQuery);
    final seconds = all.fold(0, (t, s) => t + s.duration);

    if (rematchMode) {
      return Scaffold(
        backgroundColor: p.chassis,
        body: SafeArea(
          child: Column(children: [
            RackHeader(
              title: l10n.rematchSelectedCount(rematchSelected.length),
              leading: RackBack(onPressed: exitRematchMode),
            ),
            Expanded(
              child: RematchSelectionList(
                songs: songs,
                selected: rematchSelected,
                onToggle: (id) => setState(() {
                  if (!rematchSelected.add(id)) rematchSelected.remove(id);
                }),
              ),
            ),
          ]),
        ),
        bottomNavigationBar: RematchSelectionBar(
          selectedCount: rematchSelected.length,
          totalCount: songs.length,
          onToggleAll: () => setState(() {
            final ids = songs.map((s) => s.id);
            ids.every(rematchSelected.contains) ? rematchSelected.removeAll(ids) : rematchSelected.addAll(ids);
          }),
          onConfirm: () => runRematch(all),
          onCancel: exitRematchMode,
        ),
      );
    }

    return RackScaffold(
      title: playlist.name,
      subtitle: all.isEmpty ? null : '${songsLabel(context, all.length)} · ${_length(seconds)}',
      actions: [
        if (isUpdatingFromYoutube)
          const Padding(
            padding: EdgeInsets.all(12),
            child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        if (isReordering)
          RackKey(
            label: BastidorStrings.done.of(context),
            primary: true,
            onPressed: () => setState(() => isReordering = false),
          )
        else ...[
          if (all.isNotEmpty)
            RackKey(
              icon: _searching ? Icons.close_sharp : Icons.search_sharp,
              tooltip: l10n.playlistSearchHint,
              on: _searching,
              padding: EdgeInsets.zero,
              onPressed: () => setState(() {
                _searching = !_searching;
                if (!_searching) songSearchController.clear();
              }),
            ),
          Builder(
            builder: (context) => RackKey(
              key: const Key('bastidor_folder_menu'),
              icon: Icons.more_vert_sharp,
              tooltip: BastidorStrings.more.of(context),
              padding: EdgeInsets.zero,
              onPressed: () => _menu(context, playlist, all),
            ),
          ),
        ],
      ],
      body: all.isEmpty
          ? Padding(
              padding: EdgeInsets.symmetric(horizontal: look.margin),
              child: Align(
                alignment: Alignment.topCenter,
                child: RackNotice(
                    icon: Icons.music_off_sharp, title: l10n.playlistEmptyTitle, body: l10n.playlistEmptyBody),
              ),
            )
          : NowBuilder(
              builder: (context, _, item) => isReordering
                  ? _reorder(look, songs)
                  : _list(look, l10n, music, handler, playlist, all, ordered, songs, item?.id),
            ),
    );
  }

  static String _length(int seconds) {
    final h = seconds ~/ 3600, m = seconds % 3600 ~/ 60;
    return h > 0 ? '$h h $m min' : '$m min';
  }

  Widget _reorder(RackLook look, List<Song> songs) => ReorderableListView.builder(
        padding: EdgeInsets.fromLTRB(look.margin, 0, look.margin, 24),
        itemCount: songs.length,
        onReorderItem: (from, to) => reorderVisible(songs, from, to > from ? to + 1 : to),
        itemBuilder: (context, i) => Padding(
          key: ValueKey(songs[i].id),
          padding: EdgeInsets.only(bottom: look.gap / 2),
          child: SongRow(
            title: songs[i].title,
            artist: songs[i].artist,
            seconds: songs[i].duration,
            coverPath: songs[i].artPath,
            trailing: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Icon(Icons.drag_handle_sharp, color: look.paint.ink2),
            ),
          ),
        ),
      );

  Widget _list(RackLook look, AppLocalizations l10n, MusicProvider music, AudioPlayerHandler handler,
      Playlist playlist, List<Song> all, List<Song> ordered, List<Song> songs, String? playingId) {
    final p = look.paint;
    final transitions = context.watch<PlaylistTransitionsProvider>();
    final joined = transitions.isEnabled(playlist.id) && sortBy == 'manual' && songQuery.isEmpty;
    final junctions = {
      if (joined)
        for (final v in transitions.pairs(playlist.id)) v.pair.from.id: v,
    };
    return CustomScrollView(slivers: [
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: look.margin),
        sliver: SliverToBoxAdapter(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_searching)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: RackField(
                  controller: songSearchController,
                  hint: l10n.playlistSearchHint,
                  autofocus: true,
                  clearTooltip: BastidorStrings.clear.of(context),
                ),
              )
            else ...[
              SpineStrip(
                spines: [
                  for (final s in ordered)
                    Spine(id: s.id, title: s.title, seconds: s.duration, coverPath: s.artPath),
                ],
                playingId: playingId,
                height: 84,
                playingWeight: 3,
                onTap: (spine) =>
                    playSong(handler, ordered, ordered.firstWhere((s) => s.id == spine.id), playlist.name),
              ),
              SizedBox(height: look.gap),
              Row(children: [
                Expanded(
                  child: RackKey(
                    icon: Icons.play_arrow_sharp,
                    label: BastidorStrings.follow.of(context),
                    primary: true,
                    height: 50,
                    onPressed: () => playWholePlaylist(context, playlist),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: RackKey(
                    icon: Icons.shuffle_sharp,
                    label: BastidorStrings.shuffle.of(context),
                    height: 50,
                    onPressed: () {
                      playWholePlaylist(context, playlist);
                      handler.setShuffleMode(AudioServiceShuffleMode.all);
                    },
                  ),
                ),
              ]),
              if (all.length >= 2)
                PlaylistTransitionsEntry(playlistId: playlist.id, playlistName: playlist.name, songs: all),
              const SizedBox(height: 10),
            ],
          ]),
        ),
      ),
      if (songs.isEmpty)
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: look.margin),
          sliver: SliverToBoxAdapter(
            child: RackNotice(
                icon: Icons.search_off_sharp,
                title: l10n.playlistNoResultsTitle,
                body: l10n.playlistNoResultsBody(songQuery)),
          ),
        )
      else
        SliverPadding(
          padding: EdgeInsets.fromLTRB(look.margin, 0, look.margin, 20),
          sliver: SliverList.builder(
            itemCount: songs.length,
            itemBuilder: (context, i) {
              final song = songs[i];
              final junction = i < songs.length - 1 ? junctions[song.id] : null;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Dismissible(
                  key: ValueKey(song.id),
                  background: _swipe(p.success, Icons.queue_play_next_sharp, Alignment.centerLeft),
                  secondaryBackground: _swipe(p.danger, Icons.delete_sweep_sharp, Alignment.centerRight),
                  confirmDismiss: (direction) async {
                    if (direction != DismissDirection.startToEnd) return true;
                    await playNext(song, playlist.name);
                    return false;
                  },
                  onDismissed: (_) => removeSongWithUndo(song),
                  child: SongRow(
                    title: song.title,
                    artist: song.artist,
                    seconds: song.duration,
                    coverPath: song.artPath,
                    playing: song.id == playingId,
                    dimmed: song.missing,
                    onTap: () => playSong(handler, ordered, song, playlist.name),
                    onLongPress: () => showSongActions(this.context, handler, music, song),
                    trailing: IconButton(
                      tooltip: '${BastidorStrings.more.of(context)}: ${song.title}',
                      icon: Icon(Icons.more_vert_sharp,
                          size: 20, color: song.id == playingId ? p.wellInk : p.ink2),
                      onPressed: () => showSongActions(this.context, handler, music, song),
                    ),
                  ),
                ),
                junction == null ? SizedBox(height: look.gap / 2) : _Junction(junction),
              ]);
            },
          ),
        ),
    ]);
  }

  Widget _swipe(Color color, IconData icon, Alignment side) => Container(
        color: color,
        alignment: side,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Icon(icon, color: RackLook.paintNow(context).plate, size: 26),
      );
}

/// Lo que pasa entre una canción y la siguiente.
class _Junction extends StatelessWidget {
  final PairTransitionView view;
  const _Junction(this.view);

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final ready = !view.disabled && view.transition != null;
    final text = view.disabled
        ? BastidorStrings.junctionOff
        : ready
            ? BastidorStrings.junction
            : BastidorStrings.junctionPending;
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(13) + 9,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(width: 28),
        Container(width: 3, color: ready ? p.ink : p.line),
        const SizedBox(width: 12),
        if (ready) ...[
          Icon(Icons.join_inner_sharp, size: 14, color: p.ink),
          const SizedBox(width: 5),
        ],
        Center(child: Text(text.of(context), style: RackType.label(ready ? p.ink : p.ink2))),
      ]),
    );
  }
}

/// Una canción en cualquier lista del tema.
class SongRow extends StatelessWidget {
  final String title, artist;
  final int seconds;
  final String? coverPath, coverUrl;
  final bool playing, dimmed;
  final bool? checked;
  final VoidCallback? onTap, onLongPress;
  final Widget? trailing;

  const SongRow({
    super.key,
    required this.title,
    required this.artist,
    required this.seconds,
    this.coverPath,
    this.coverUrl,
    this.playing = false,
    this.dimmed = false,
    this.checked,
    this.onTap,
    this.onLongPress,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final ink2 = playing ? p.wellInk2 : p.ink2;
    return RackPanel(
      sheet: playing ? RackSheet.well : RackSheet.plate,
      child: Semantics(
        selected: playing || (checked ?? false),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Opacity(
            opacity: dimmed ? .55 : 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 58),
              child: Row(children: [
                const SizedBox(width: 7),
                if (checked != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: Icon(checked! ? Icons.check_box_sharp : Icons.check_box_outline_blank_sharp,
                        color: checked! ? p.ink : p.ink2),
                  ),
                RackCover(path: coverPath, url: coverUrl, title: title, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RackType.row(playing ? p.lamp : p.ink, size: 17)),
                        const SizedBox(height: 1),
                        Text(artist,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.body(ink2, size: 14)),
                      ],
                    ),
                  ),
                ),
                if (seconds > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 8, right: 4),
                    child: Text(clockOf(seconds), style: RackType.digits(ink2, size: 14)),
                  ),
                trailing ?? const SizedBox(width: 8),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
