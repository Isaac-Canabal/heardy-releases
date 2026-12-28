import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/playlist.dart';
import '../../models/remote_track_record.dart';
import '../../models/song.dart';
import '../../providers/music_provider.dart';
import '../../screens/logic/playlist_detail_mixin.dart';
import '../../screens/online_playlist_detail_screen.dart';
import '../../services/audio_player_handler.dart';
import '../../services/database_helper.dart';
import '../../services/online_playlist_logic.dart';
import '../../services/playlist_queue_logic.dart';
import '../../services/stream_resolver.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/playlist_actions.dart';
import '../../widgets/rematch_review_sheet.dart';
import '../../widgets/transition_playlist_entry.dart';
import 'noir_art.dart';
import 'noir_icons.dart';
import 'noir_library.dart';
import 'noir_strings.dart';
import 'noir_style.dart';
import 'noir_summary.dart';
import 'noir_widgets.dart';

/// La playlist ya no existe: se borró desde otra pantalla.
class _Gone extends StatelessWidget {
  const _Gone();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: NoirColors.ground,
      body: NoirEmpty(
        title: l10n.playlistGoneTitle,
        body: l10n.playlistGoneBody,
        action: NoirButton(l10n.commonBack, onTap: () => Navigator.of(context).pop()),
      ),
    );
  }
}

/// Portada a sangre que se funde con el fondo, título, y los dos botones.
class _Header extends StatelessWidget {
  final Playlist playlist;
  final bool empty;
  final VoidCallback onPlay;
  final VoidCallback onShuffle;
  final List<Widget> actions;
  const _Header(
      {required this.playlist, required this.empty, required this.onPlay, required this.onShuffle, required this.actions});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 620;
        final gutter = wide ? 32.0 : kNoirGutter;
        final top = MediaQuery.paddingOf(context).top;
        return NoirSummary(
          playlistId: playlist.id,
          builder: (context, summary) => Stack(children: [
            Positioned(
              top: 0,
              right: 0,
              left: wide ? box.maxWidth * .4 : 0,
              bottom: 0,
              child: ExcludeSemantics(
                child: Stack(fit: StackFit.expand, children: [
                  NoirCover(path: summary?.coverArtPath, url: summary?.thumbnailUrl, seed: playlist.id, decode: 480),
                  const ColoredBox(color: Color(0x33040203)),
                  // El título tiene que leerse también sobre una portada blanca.
                  const NoirFade(stops: [.2, .9]),
                  if (wide) const NoirFade(from: Alignment.centerRight, to: Alignment.centerLeft, stops: [.3, 1]),
                ]),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(gutter, top + 8, gutter - 3, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  NoirRound(NoirGlyph.previous,
                      dark: true,
                      label: AppLocalizations.of(context)!.commonBack,
                      onTap: () => Navigator.of(context).maybePop()),
                  const Spacer(),
                  for (final a in actions) Padding(padding: const EdgeInsets.only(left: 4), child: a),
                ]),
                SizedBox(height: wide ? 52 : 128),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? box.maxWidth * .62 : double.infinity),
                  child: Semantics(
                    header: true,
                    child: Text(playlist.name,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                        style: noirSerif(41)),
                  ),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                      child: Text(noirSummaryText(context, summary),
                          style: noirSans(14, color: const Color(0xFFC4B7B7)))),
                  if (!empty) ...[
                    NoirIconButton(NoirGlyph.shuffle,
                        key: const Key('noir_playlist_shuffle'),
                        box: 48,
                        label: NoirStrings.shuffle.of(context),
                        onTap: onShuffle),
                    const SizedBox(width: 10),
                    NoirRingPlay(
                        key: const Key('noir_playlist_play'),
                        size: 60,
                        stroke: 1.8,
                        label: NoirStrings.play.of(context, {'name': playlist.name}),
                        onTap: onPlay),
                    const SizedBox(width: 3),
                  ],
                ]),
              ]),
            ),
          ]),
        );
      });
}

/// Lo que se ve al deslizar una fila hacia un lado.
class _SwipeHint extends StatelessWidget {
  final NoirGlyph glyph;
  final Color color;
  final bool end;
  const _SwipeHint(this.glyph, this.color, {this.end = false});

  @override
  Widget build(BuildContext context) => Container(
        alignment: end ? Alignment.centerRight : Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(12)),
        child: NoirIcon(glyph, color: color),
      );
}

class NoirPlaylist extends StatefulWidget {
  final String playlistId;
  const NoirPlaylist({super.key, required this.playlistId});

  @override
  State<NoirPlaylist> createState() => _NoirPlaylistState();
}

class _NoirPlaylistState extends State<NoirPlaylist> with PlaylistDetailMixin {
  @override
  String get playlistId => widget.playlistId;

  void _options(Playlist playlist, List<Song> songs) {
    final l10n = AppLocalizations.of(context)!;
    final hasUrl = playlist.originalUrl?.isNotEmpty ?? false;
    showNoirMenu(context, title: playlist.name, items: [
      NoirMenuItem(NoirGlyph.sort, l10n.playlistSortTooltip, () => _sort(l10n)),
      if (songs.length > 1)
        NoirMenuItem(
            NoirGlyph.drag,
            l10n.playlistModifyOrder,
            () => setState(() {
                  isReordering = true;
                  sortBy = 'manual';
                })),
      if (songs.isNotEmpty)
        NoirMenuItem(
            NoirGlyph.search,
            l10n.rematchTooltip,
            () => setState(() {
                  rematchMode = true;
                  isReordering = false;
                  rematchSelected.clear();
                })),
      if (hasUrl && !isUpdatingFromYoutube)
        NoirMenuItem(NoirGlyph.refresh, l10n.playlistUpdateFromYoutube, () => updateFromYoutube(playlist)),
      NoirMenuItem(NoirGlyph.edit, l10n.commonRename, () => showRenamePlaylist(context, playlist)),
      NoirMenuItem(NoirGlyph.trash, l10n.commonDelete, () => confirmDeletePlaylist(context, playlist), danger: true),
    ]);
  }

  void _sort(AppLocalizations l10n) => showNoirMenu(context, title: l10n.playlistSortTooltip, items: [
        for (final (value, label, glyph) in [
          ('manual', l10n.playlistSortImportOrder, NoirGlyph.queue),
          ('artist', l10n.playlistSortArtist, NoirGlyph.person),
          ('title', l10n.playlistSortTitle, NoirGlyph.music),
          ('duration', l10n.playlistSortDuration, NoirGlyph.clock),
        ])
          NoirMenuItem(glyph, label, () => setState(() => sortBy = value), selected: sortBy == value),
      ]);

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final handler = context.read<AudioPlayerHandler>();
    final l10n = AppLocalizations.of(context)!;
    final playlist = music.playlists.where((p) => p.id == playlistId).firstOrNull;
    if (playlist == null) return const _Gone();

    final all = music.currentPlaylistSongs;
    final ordered = orderedSongs(all);
    final shown = filterSongsByQuery(ordered, songQuery);

    if (rematchMode) return _rematch(l10n, all, shown);

    return Scaffold(
      backgroundColor: NoirColors.ground,
      body: Column(children: [
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final gutter = box.maxWidth >= 620 ? 32.0 : kNoirGutter;
            return CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  playlist: playlist,
                  empty: all.isEmpty,
                  onPlay: () => playWholePlaylist(context, playlist),
                  onShuffle: () {
                    final mixed = [...all]..shuffle();
                    playSong(handler, mixed, mixed.first, playlist.name);
                  },
                  actions: [
                    if (isUpdatingFromYoutube)
                      const SizedBox.square(
                          dimension: 44,
                          child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2))),
                    if (isReordering)
                      NoirRound(NoirGlyph.check,
                          filled: true,
                          label: l10n.playlistFinishEditing,
                          onTap: () => setState(() => isReordering = false))
                    else
                      NoirRound(NoirGlyph.dots,
                          key: const Key('noir_playlist_options'),
                          dark: true,
                          label: NoirStrings.listenOptions.of(context),
                          onTap: () => _options(playlist, all)),
                  ],
                ),
              ),
              if (all.length > 8 || songQuery.isNotEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 6),
                  sliver: SliverToBoxAdapter(
                    child: TextField(
                      controller: songSearchController,
                      style: noirSans(14),
                      decoration: noirField(
                        l10n.playlistSearchHint,
                        prefix: const NoirIcon(NoirGlyph.search, size: 19, color: NoirColors.soft),
                        suffix: songQuery.isEmpty
                            ? null
                            : NoirIconButton(NoirGlyph.close,
                                size: 17, label: NoirStrings.clear.of(context), onTap: songSearchController.clear),
                      ),
                    ),
                  ),
                ),
              if (all.length >= 2)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: gutter - 16, vertical: 2),
                    child:
                        PlaylistTransitionsEntry(playlistId: playlist.id, playlistName: playlist.name, songs: all),
                  ),
                ),
              if (all.isEmpty)
                SliverToBoxAdapter(child: NoirEmpty(title: l10n.playlistEmptyTitle, body: l10n.playlistEmptyBody))
              else if (shown.isEmpty)
                SliverToBoxAdapter(
                    child: NoirEmpty(title: l10n.playlistNoResultsTitle, body: l10n.playlistNoResultsBody(songQuery)))
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(gutter, 4, gutter - 8, 28),
                  sliver: isReordering
                      ? SliverReorderableList(
                          itemCount: shown.length,
                          // ignore: deprecated_member_use
                          // ignore: deprecated_member_use
                        onReorder: (from, to) => reorderVisible(shown, from, to),
                          proxyDecorator: _lifted,
                          itemBuilder: (context, i) => _Movable(
                            key: Key(shown[i].id),
                            index: i,
                            child: NoirSongRow(song: shown[i], onTap: () {}, showTime: false),
                          ),
                        )
                      : SliverList.builder(
                          itemCount: shown.length,
                          itemBuilder: (context, i) => _song(context, handler, music, shown[i], ordered, playlist.name),
                        ),
                ),
            ]);
          }),
        ),
        const NoirRouteMini(),
      ]),
    );
  }

  Widget _song(BuildContext context, AudioPlayerHandler handler, MusicProvider music, Song song, List<Song> ordered,
      String name) {
    void actions() => showSongActions(context, handler, music, song);
    return Dismissible(
      key: Key(song.id),
      background: _SwipeHint(NoirGlyph.queue, AppTheme.primaryLight),
      secondaryBackground: _SwipeHint(NoirGlyph.trash, AppColors.danger, end: true),
      confirmDismiss: (direction) async {
        if (direction != DismissDirection.startToEnd) return true;
        await playNext(song, name);
        return false;
      },
      onDismissed: (_) => removeSongWithUndo(song),
      child: NoirSongRow(
        song: song,
        onTap: () => playSong(handler, ordered, song, name),
        onLongPress: actions,
        trailing: [
          NoirIconButton(NoirGlyph.dotsVertical,
              size: 18,
              color: NoirColors.faint,
              label: NoirStrings.options.of(context, {'name': song.title}),
              onTap: actions),
        ],
      ),
    );
  }

  Widget _rematch(AppLocalizations l10n, List<Song> all, List<Song> shown) => Scaffold(
        backgroundColor: NoirColors.ground,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
              child: Row(children: [
                NoirRound(NoirGlyph.close, label: l10n.commonCancel, onTap: exitRematchMode),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(l10n.rematchSelectedCount(rematchSelected.length), style: noirSerif(25, height: 1.15))),
              ]),
            ),
            Expanded(
              child: Material(
                type: MaterialType.transparency,
                child: RematchSelectionList(
                  songs: shown,
                  selected: rematchSelected,
                  onToggle: (id) => setState(() {
                    if (!rematchSelected.add(id)) rematchSelected.remove(id);
                  }),
                ),
              ),
            ),
          ]),
        ),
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
      );
}

Widget _lifted(Widget child, int _, Animation<double> __) => Material(color: const Color(0xFF1C1415), child: child);

class _Movable extends StatelessWidget {
  final int index;
  final Widget child;
  const _Movable({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: IgnorePointer(child: child)),
        ReorderableDragStartListener(
          index: index,
          child: const MouseRegion(
            cursor: SystemMouseCursors.grab,
            child: SizedBox.square(
                dimension: 48, child: Center(child: NoirIcon(NoirGlyph.drag, color: NoirColors.soft))),
          ),
        ),
      ]);
}

/// Detalle de una playlist online: suena por streaming y no se descarga.
class NoirOnlinePlaylist extends StatefulWidget {
  final String playlistId;
  const NoirOnlinePlaylist({super.key, required this.playlistId});

  @override
  State<NoirOnlinePlaylist> createState() => _NoirOnlinePlaylistState();
}

class _NoirOnlinePlaylistState extends State<NoirOnlinePlaylist> {
  List<RemoteTrackRecord>? _tracks;
  final Set<String> _hidden = {};
  bool _reordering = false;
  StreamSubscription<StreamPlaybackError>? _errors;

  @override
  void initState() {
    super.initState();
    _load();
    _errors = context.read<AudioPlayerHandler>().streamErrors.listen(_onError);
  }

  @override
  void dispose() {
    _errors?.cancel();
    super.dispose();
  }

  void _onError(StreamPlaybackError error) {
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(error.skipped ? l10n.exploreStreamTrackSkipped : l10n.searchStreamPlaybackFailed),
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _load() async {
    final tracks = await DatabaseHelper.instance.getRemoteTracksForPlaylist(widget.playlistId);
    if (mounted) setState(() => _tracks = tracks);
  }

  void _remove(RemoteTrackRecord track) {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
    setState(() => _hidden.add(track.videoId));
    var undone = false;
    messenger
        .showSnackBar(SnackBar(
          content: Text(l10n.playlistDeletedSnack(track.title)),
          action: SnackBarAction(
            label: l10n.playlistUndo,
            onPressed: () {
              undone = true;
              if (mounted) setState(() => _hidden.remove(track.videoId));
            },
          ),
        ))
        .closed
        .then((_) async {
      if (undone) return;
      await DatabaseHelper.instance.removeRemoteTrackFromPlaylist(widget.playlistId, track.videoId);
      if (mounted) await _load();
      _hidden.remove(track.videoId);
    });
  }

  Future<void> _reorder(List<RemoteTrackRecord> shown, int from, int to) async {
    final ids = reorderedIds([for (final t in shown) t.videoId], from, to);
    final byId = {for (final t in _tracks!) t.videoId: t};
    setState(() => _tracks = [for (final id in ids) byId[id]!]);
    await DatabaseHelper.instance.reorderRemoteTracks(widget.playlistId, ids);
  }

  void _options(Playlist playlist, bool movable) {
    final l10n = AppLocalizations.of(context)!;
    showNoirMenu(context, title: playlist.name, items: [
      if (movable)
        NoirMenuItem(NoirGlyph.drag, l10n.playlistModifyOrder, () => setState(() => _reordering = true)),
      NoirMenuItem(NoirGlyph.edit, l10n.commonRename, () => showRenamePlaylist(context, playlist)),
      NoirMenuItem(NoirGlyph.trash, l10n.commonDelete, () => confirmDeletePlaylist(context, playlist), danger: true),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final playlist =
        context.watch<MusicProvider>().playlists.where((p) => p.id == widget.playlistId).firstOrNull;
    if (playlist == null) return const _Gone();
    final shown = [for (final t in _tracks ?? const <RemoteTrackRecord>[]) if (!_hidden.contains(t.videoId)) t];
    void play([String? from]) => playOnlinePlaylistWithFeedback(context, playlist.id, startVideoId: from);
    return Scaffold(
      backgroundColor: NoirColors.ground,
      body: Column(children: [
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final gutter = box.maxWidth >= 620 ? 32.0 : kNoirGutter;
            return CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  playlist: playlist,
                  empty: shown.isEmpty,
                  onPlay: play,
                  onShuffle: () => playOnlinePlaylistWithFeedback(this.context, playlist.id, shuffle: true),
                  actions: [
                    _reordering
                        ? NoirRound(NoirGlyph.check,
                            filled: true,
                            label: l10n.playlistFinishEditing,
                            onTap: () => setState(() => _reordering = false))
                        : NoirRound(NoirGlyph.dots,
                            dark: true,
                            label: NoirStrings.listenOptions.of(context),
                            onTap: () => _options(playlist, shown.length > 1)),
                  ],
                ),
              ),
              if (_tracks != null && shown.isEmpty)
                SliverToBoxAdapter(
                    child: NoirEmpty(title: l10n.onlinePlaylistEmptyTitle, body: l10n.onlinePlaylistEmptyBody)),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gutter, 10, gutter - 8, 28),
                sliver: _reordering
                    ? SliverReorderableList(
                        itemCount: shown.length,
                        // ignore: deprecated_member_use
                        onReorder: (from, to) => _reorder(shown, from, to),
                        proxyDecorator: _lifted,
                        itemBuilder: (context, i) => _Movable(
                            key: Key('online_reorder_${shown[i].videoId}'), index: i, child: _row(shown[i], null, false)),
                      )
                    : SliverList.builder(
                        itemCount: shown.length,
                        itemBuilder: (context, i) => Dismissible(
                          key: Key('online_track_${shown[i].videoId}'),
                          direction: DismissDirection.endToStart,
                          background: _SwipeHint(NoirGlyph.trash, AppColors.danger, end: true),
                          onDismissed: (_) => _remove(shown[i]),
                          child: NoirPlayingBuilder(
                            builder: (context, id, _) =>
                                _row(shown[i], () => play(shown[i].videoId), id == shown[i].videoId),
                          ),
                        ),
                      ),
              ),
            ]);
          }),
        ),
        const NoirRouteMini(),
      ]),
    );
  }

  Widget _row(RemoteTrackRecord track, VoidCallback? onTap, bool active) => NoirRow(
        leading: NoirCover(url: track.thumbnailUrl, seed: track.videoId, size: 46, radius: 9),
        title: track.title,
        subtitle: track.artist ?? '',
        time: (track.durationSeconds ?? 0) > 0 ? noirClock(Duration(seconds: track.durationSeconds!)) : null,
        active: active,
        onTap: onTap,
      );
}
