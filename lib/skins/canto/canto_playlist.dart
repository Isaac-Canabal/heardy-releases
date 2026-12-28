import 'dart:math' as math;

import 'package:audio_service/audio_service.dart' show AudioServiceShuffleMode;
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/playlist.dart';
import '../../models/song.dart';
import '../../providers/guide_controller.dart';
import '../../providers/music_provider.dart';
import '../../screens/heardy_mixer_screen.dart';
import '../../screens/logic/playlist_detail_mixin.dart';
import '../../screens/online_playlist_detail_screen.dart';
import '../../services/audio_player_handler.dart';
import '../../services/playlist_queue_logic.dart';
import '../../services/statistics_service.dart' show formatListenTime;
import '../../widgets/guide_target.dart';
import '../../widgets/mini_player.dart';
import '../../widgets/playlist_actions.dart';
import '../../widgets/rematch_review_sheet.dart';
import '../../widgets/transition_playlist_entry.dart';
import '../skin_page.dart';
import 'canto_lettering.dart';
import 'canto_logic.dart';
import 'canto_options.dart';
import 'canto_spine.dart';
import 'canto_strings.dart';
import 'canto_widgets.dart';

/// Una playlist por dentro: las fundas para hojear o la lista de lomos.
class CantoPlaylist extends StatefulWidget {
  final String playlistId;
  const CantoPlaylist({super.key, required this.playlistId});

  @override
  State<CantoPlaylist> createState() => _CantoPlaylistState();
}

class _CantoPlaylistState extends State<CantoPlaylist> with PlaylistDetailMixin {
  bool? _listed;
  bool _searching = false;
  final _searchFocus = FocusNode();

  @override
  String get playlistId => widget.playlistId;

  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  void _openSearch() => setState(() {
        _searching = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _searchFocus.requestFocus());
      });

  Future<void> _shuffle(Playlist playlist) async {
    final handler = context.read<AudioPlayerHandler>();
    await context.read<MusicProvider>().playPlaylistFromStart(playlist.id, handler);
    await handler.setShuffleMode(AudioServiceShuffleMode.all);
  }

  void _sortMenu(AppLocalizations l10n) => showCantoActions(context, title: l10n.playlistSortTooltip, actions: [
        for (final (value, label, icon) in [
          ('manual', l10n.playlistSortImportOrder, Icons.format_list_numbered_rounded),
          ('artist', l10n.playlistSortArtist, Icons.person_outline_rounded),
          ('title', l10n.playlistSortTitle, Icons.sort_by_alpha_rounded),
          ('duration', l10n.playlistSortDuration, Icons.timer_outlined),
        ])
          cantoAction(icon, label, () => setState(() => sortBy = value), trailing: sortBy == value ? '✓' : null),
      ]);

  void _transitions(Playlist playlist, List<Song> songs) => showModalBottomSheet<void>(
        context: context,
        shape: const RoundedRectangleBorder(),
        builder: (sheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              PlaylistTransitionsEntry(playlistId: playlist.id, playlistName: playlist.name, songs: songs),
            ]),
          ),
        ),
      );

  void _menu(Playlist playlist, List<Song> songs, bool listed) {
    final l10n = AppLocalizations.of(context)!;
    final some = songs.isNotEmpty;
    showCantoActions(context, title: playlist.name, actions: [
      if (some) cantoAction(Icons.search_rounded, CantoStrings.searchHere.of(context), _openSearch),
      if (some) cantoAction(Icons.shuffle_rounded, CantoStrings.shuffle.of(context), () => _shuffle(playlist)),
      if (songs.length >= 2) cantoAction(Icons.join_inner_rounded, CantoStrings.transitions.of(context), () => _transitions(playlist, songs)),
      if (some) cantoAction(Icons.graphic_eq_rounded, CantoStrings.mixTwo.of(context), () => Navigator.of(context).push(HeardyMixerScreen.route())),
      if (some) cantoAction(Icons.sort_rounded, l10n.playlistSortTooltip, () => _sortMenu(l10n)),
      if (songs.length >= 2)
        cantoAction(Icons.swap_vert_rounded, l10n.playlistModifyOrder, () => setState(() {
              isReordering = true;
              sortBy = 'manual';
              _listed = true;
            })),
      if (some)
        cantoAction(Icons.manage_search_rounded, l10n.rematchTooltip, () => setState(() {
              rematchMode = true;
              isReordering = false;
              rematchSelected.clear();
            })),
      if ((playlist.originalUrl ?? '').isNotEmpty)
        cantoAction(Icons.sync_rounded, l10n.playlistUpdateFromYoutube, () {
          if (!isUpdatingFromYoutube) updateFromYoutube(playlist);
        }),
      cantoAction(Icons.add_rounded, CantoStrings.bringHere.of(context), () {
        final shell = SkinShellScope.maybeOf(context);
        if (shell != null) {
          shell.selectPage(SkinPage.add);
        } else {
          final outer = _shellBehind;
          Navigator.of(context).popUntil((r) => r.isFirst);
          outer?.selectPage(SkinPage.add);
        }
      }),
      cantoAction(Icons.edit_outlined, l10n.commonRename, () => showRenamePlaylist(context, playlist)),
      cantoAction(Icons.delete_outline_rounded, l10n.commonDelete, () async {
        final nav = Navigator.of(context);
        await confirmDeletePlaylist(context, playlist);
        if (mounted && !context.read<MusicProvider>().playlists.any((p) => p.id == playlist.id)) await nav.maybePop();
      }),
    ]);
  }

  /// En el móvil esta ruta va por encima del armazón: se busca debajo.
  SkinShell? get _shellBehind {
    SkinShell? found;
    void visit(Element e) {
      if (found != null) return;
      if (e.widget is SkinShellScope) {
        found = (e.widget as SkinShellScope).shell;
        return;
      }
      e.visitChildren(visit);
    }

    (Navigator.of(context).context as Element).visitChildren(visit);
    return found;
  }

  void _songMenu(Song song, Playlist playlist, List<Song> ordered) {
    final l10n = AppLocalizations.of(context)!;
    final handler = context.read<AudioPlayerHandler>();
    showCantoActions(context, title: song.title, actions: [
      cantoAction(Icons.play_arrow_rounded, CantoStrings.play.of(context), () => playSong(handler, ordered, song, playlist.name)),
      cantoAction(Icons.playlist_play_rounded, CantoStrings.playNext.of(context), () => playNext(song, playlist.name)),
      cantoAction(Icons.more_horiz_rounded, l10n.exploreTrackMoreTooltip, () => showSongActions(context, handler, context.read<MusicProvider>(), song)),
      cantoAction(Icons.delete_outline_rounded, l10n.commonDelete, () => removeSongWithUndo(song)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    final guided = context.select<GuideController?, bool>((g) => g?.active ?? false);
    final music = context.watch<MusicProvider>();
    final playlist = music.playlists.where((p) => p.id == playlistId).firstOrNull;
    if (playlist == null) {
      return Scaffold(
        backgroundColor: look.wall.wall,
        body: SafeArea(
          child: CantoEmpty(
            title: l10n.playlistGoneTitle,
            body: l10n.playlistGoneBody,
            action: CantoButton(l10n.commonBack, onTap: () => Navigator.of(context).maybePop()),
          ),
        ),
      );
    }
    if (playlist.isOnline) return OnlinePlaylistDetailScreen(playlistId: playlist.id);

    final ready = music.currentPlaylistId == playlistId;
    final all = ready ? music.currentPlaylistSongs : const <Song>[];
    final ordered = orderedSongs(all);
    final visible = filterSongsByQuery(ordered, songQuery);
    final listed = _listed ?? look.inside == CantoInside.lista;
    final handler = context.read<AudioPlayerHandler>();
    final metrics = SpineMetrics(look, const {});
    void play(Song s) => playSong(handler, ordered, s, playlist.name);

    return Scaffold(
      backgroundColor: look.wall.wall,
      bottomNavigationBar: rematchMode
          ? RematchSelectionBar(
              selectedCount: rematchSelected.length,
              totalCount: visible.length,
              onToggleAll: () => setState(() {
                final ids = visible.map((s) => s.id);
                ids.every(rematchSelected.contains) ? rematchSelected.removeAll(ids) : rematchSelected.addAll(ids);
              }),
              onConfirm: () => runRematch(all),
              onCancel: exitRematchMode,
            )
          : const MiniPlayer(),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 620 && box.maxHeight >= 380;
            final asList = listed || isReordering || rematchMode || _searching;
            final showList = wide || asList;
            Widget list() => _list(look, l10n, playlist, all, ordered, visible, metrics, play);
            Widget flip() => CantoFlip(
                  songs: ordered,
                  look: look,
                  onPlay: play,
                  onMenu: (s) => _songMenu(s, playlist, ordered),
                );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(look, l10n, playlist, all, listed, wide),
                if (_searching) _searchField(l10n, look),
                if (guided && all.length >= 2 && !rematchMode)
                  PlaylistTransitionsEntry(playlistId: playlist.id, playlistName: playlist.name, songs: all),
                Expanded(
                  child: !ready
                      ? const SizedBox()
                      : all.isEmpty
                          ? CantoEmpty(title: l10n.playlistEmptyTitle, body: l10n.playlistEmptyBody)
                          : wide && !isReordering && !rematchMode
                              ? Row(children: [
                                  Expanded(flex: 9, child: flip()),
                                  Expanded(flex: 10, child: list()),
                                ])
                              : showList
                                  ? list()
                                  : flip(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(CantoLook look, AppLocalizations l10n, Playlist playlist, List<Song> all, bool listed, bool wide) {
    final seconds = all.fold<int>(0, (a, s) => a + s.duration);
    final editing = isReordering || rematchMode;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.commonBack,
                icon: Icon(Icons.arrow_back_rounded, color: look.ink),
                onPressed: () => rematchMode ? exitRematchMode() : Navigator.of(context).maybePop(),
              ),
              const Spacer(),
              if (isUpdatingFromYoutube)
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: look.ink)),
                ),
              if (isReordering) CantoLink(l10n.playlistFinishEditing, onTap: () => setState(() => isReordering = false)),
              if (!editing)
                IconButton(
                  key: const Key('canto_playlist_menu'),
                  tooltip: CantoStrings.options.of(context),
                  icon: Icon(Icons.more_vert_rounded, color: look.ink),
                  onPressed: () => _menu(playlist, all, listed),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 14, right: 6),
            child: Semantics(
              header: true,
              child: Text(rematchMode ? l10n.rematchSelectedCount(rematchSelected.length) : playlist.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CantoLettering.heading(look, playlist.name.length > 34 ? 23 : (playlist.name.length > 20 ? 28 : 35))),
            ),
          ),
          if (all.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text('${cantoSongCount(context, all.length)}   ${formatListenTime(seconds)}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink2, fontSize: 13)),
                  ),
                  if (!wide && !editing && !_searching)
                    CantoLink(
                      (listed ? CantoStrings.flip : CantoStrings.list).of(context),
                      key: const Key('canto_view_toggle'),
                      onTap: () => setState(() => _listed = !listed),
                    )
                  else
                    const SizedBox(height: 44),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _searchField(AppLocalizations l10n, CantoLook look) => Padding(
        padding: const EdgeInsets.fromLTRB(kCantoGutter, 4, kCantoGutter, 8),
        child: TextField(
          controller: songSearchController,
          focusNode: _searchFocus,
          style: TextStyle(color: look.ink),
          decoration: InputDecoration(
            hintText: l10n.playlistSearchHint,
            prefixIcon: Icon(Icons.search_rounded, color: look.ink),
            suffixIcon: IconButton(
              tooltip: CantoStrings.close.of(context),
              icon: Icon(Icons.close_rounded, color: look.ink),
              onPressed: () {
                songSearchController.clear();
                setState(() => _searching = false);
              },
            ),
          ),
        ),
      );

  Widget _list(CantoLook look, AppLocalizations l10n, Playlist playlist, List<Song> all, List<Song> ordered, List<Song> visible, SpineMetrics metrics,
      ValueChanged<Song> play) {
    if (visible.isEmpty) return CantoEmpty(title: l10n.playlistNoResultsTitle, body: l10n.playlistNoResultsBody(songQuery));
    if (rematchMode) {
      return RematchSelectionList(
        songs: visible,
        selected: rematchSelected,
        onToggle: (id) => setState(() => rematchSelected.contains(id) ? rematchSelected.remove(id) : rematchSelected.add(id)),
      );
    }
    Widget row(Song s, String? playing, {Widget? trailing}) {
      final item = SpineItem.of(s);
      return Padding(
        padding: const EdgeInsets.fromLTRB(kCantoGutter, 0, kCantoGutter, 3),
        child: Semantics(
          button: true,
          selected: s.id == playing,
          label: '${s.title}, ${s.artist}, ${cantoClock(s.duration)}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: isReordering ? null : () => play(s),
            onLongPress: isReordering ? null : () => _songMenu(s, playlist, ordered),
            onSecondaryTap: isReordering ? null : () => _songMenu(s, playlist, ordered),
            child: CantoLyingSpine(
              item: item,
              metrics: metrics,
              playing: s.id == playing,
              shelfId: playlist.id,
              trailing: trailing ??
                  IconButton(
                    tooltip: CantoStrings.songOptions.of(context),
                    icon: const Icon(Icons.more_vert_rounded, size: 20),
                    onPressed: () => _songMenu(s, playlist, ordered),
                  ),
            ),
          ),
        ),
      );
    }

    return CantoNow(
      builder: (context, now) => isReordering
          ? ReorderableListView.builder(
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.only(top: 4, bottom: 20),
              itemCount: visible.length,
              itemExtent: 55,
              // ignore: deprecated_member_use
              onReorder: (from, to) => reorderVisible(visible, from, to),
              itemBuilder: (context, i) => KeyedSubtree(
                key: ValueKey(visible[i].id),
                child: row(
                  visible[i],
                  now?.id,
                  trailing: ReorderableDragStartListener(
                    index: i,
                    child: const SizedBox.square(dimension: 48, child: Icon(Icons.drag_handle_rounded)),
                  ),
                ),
              ),
            )
          : _JumpList(
              key: ValueKey('$sortBy$songQuery'),
              look: look,
              count: visible.length,
              extent: 55,
              jumps: switch (sortBy) {
                'artist' => letterJumps([for (final s in visible) s.artist]),
                'title' => letterJumps([for (final s in visible) s.title]),
                _ => const [],
              },
              initial: math.max(0, visible.indexWhere((s) => s.id == now?.id)),
              builder: (context, i) => row(visible[i], now?.id),
            ),
    );
  }
}

/// Lista larga con saltos: letras si está ordenada, barra arrastrable si no.
class _JumpList extends StatefulWidget {
  final CantoLook look;
  final int count, initial;
  final double extent;
  final List<(String, int)> jumps;
  final IndexedWidgetBuilder builder;
  const _JumpList({super.key, required this.look, required this.count, required this.extent, required this.jumps, required this.initial, required this.builder});

  @override
  State<_JumpList> createState() => _JumpListState();
}

class _JumpListState extends State<_JumpList> {
  // Con unas pocas canciones se empieza por el principio, no a media lista.
  late final _scroll = ScrollController(initialScrollOffset: widget.initial > 8 ? (widget.initial - 2) * widget.extent : 0);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _letterAt(double y, double height) {
    final j = widget.jumps[(y / height * widget.jumps.length).floor().clamp(0, widget.jumps.length - 1)];
    _scroll.jumpTo(math.min(j.$2 * widget.extent, _scroll.position.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) {
    final letters = widget.count > 24 && widget.jumps.length > 3;
    final list = ListView.builder(
      controller: _scroll,
      padding: EdgeInsets.only(top: 4, bottom: 20, right: letters ? 16 : 0),
      itemExtent: widget.extent,
      itemCount: widget.count,
      itemBuilder: widget.builder,
    );
    if (!letters) {
      return RawScrollbar(
        controller: _scroll,
        interactive: true,
        thumbVisibility: widget.count > 24,
        thumbColor: widget.look.bar,
        radius: Radius.zero,
        thickness: 8,
        minThumbLength: 48,
        child: ScrollConfiguration(behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false), child: list),
      );
    }
    return Stack(
      children: [
        list,
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          width: 30,
          child: LayoutBuilder(
            builder: (context, box) => ExcludeSemantics(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _letterAt(d.localPosition.dy, box.maxHeight),
                onVerticalDragUpdate: (d) => _letterAt(d.localPosition.dy, box.maxHeight),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    height: math.max(box.maxHeight, widget.jumps.length * 15),
                    width: 30,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (final (l, _) in widget.jumps)
                          Text(l, textScaler: TextScaler.noScaling, style: TextStyle(color: widget.look.ink, fontSize: 11, height: 1.2, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Las fundas puestas en fila: se pasa la de delante con el dedo, y la regla de
/// abajo (un tramo por canción, tan largo como dura) salta a cualquiera.
class CantoFlip extends StatefulWidget {
  final List<Song> songs;
  final CantoLook look;
  final ValueChanged<Song> onPlay;
  final ValueChanged<Song> onMenu;
  const CantoFlip({super.key, required this.songs, required this.look, required this.onPlay, required this.onMenu});

  @override
  State<CantoFlip> createState() => _CantoFlipState();
}

class _CantoFlipState extends State<CantoFlip> with SingleTickerProviderStateMixin {
  late final _page = AnimationController.unbounded(vsync: this, value: _startIndex().toDouble());
  late int _front = _page.value.round();

  int _startIndex() {
    final id = context.read<AudioPlayerHandler>().mediaItem.value?.id;
    return math.max(0, widget.songs.indexWhere((s) => s.id == id));
  }

  int get _last => widget.songs.length - 1;

  @override
  void initState() {
    super.initState();
    _page.addListener(() {
      final i = _page.value.round().clamp(0, _last);
      if (i != _front) setState(() => _front = i);
    });
  }

  @override
  void didUpdateWidget(CantoFlip old) {
    super.didUpdateWidget(old);
    if (_page.value > _last) _page.value = math.max(0, _last).toDouble();
    _front = _front.clamp(0, math.max(0, _last));
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _go(int index) {
    final to = index.clamp(0, _last).toDouble();
    if (MediaQuery.disableAnimationsOf(context)) {
      _page.value = to;
    } else {
      _page.animateTo(to, duration: const Duration(milliseconds: 320), curve: const Cubic(.32, .72, 0, 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.songs.isEmpty) return const SizedBox();
    final look = widget.look;
    final song = widget.songs[_front.clamp(0, _last)];
    final arrows = SkinShellScope.maybeOf(context)?.isDesktop ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: GuideTarget(
            GuideTargetId.skin4,
            child: LayoutBuilder(builder: (context, box) {
              final size = math.max(0.0, math.min(box.maxWidth - 62, box.maxHeight - 48)).clamp(0.0, 460.0);
              return Listener(
                onPointerSignal: (e) {
                  if (e is PointerScrollEvent && !_page.isAnimating) _go(_front + (e.scrollDelta.dy + e.scrollDelta.dx > 0 ? 1 : -1));
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: (d) => _page.value = (_page.value - d.delta.dx / math.max(1, size)).clamp(-.25, _last + .25),
                  onHorizontalDragEnd: (d) {
                    final v = d.primaryVelocity ?? 0;
                    _go(v.abs() > 300 ? (v < 0 ? _page.value.floor() + 1 : _page.value.ceil() - 1) : _page.value.round());
                  },
                  onHorizontalDragCancel: () => _go(_page.value.round()),
                  child: AnimatedBuilder(animation: _page, builder: (context, _) => _stack(look, size, box.maxWidth)),
                ),
              );
            }),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(kCantoGutter, 14, kCantoGutter - 6, 0),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(song.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: CantoLettering.heading(look, song.title.length > 24 ? 18 : 23)),
                    const SizedBox(height: 2),
                    Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink, fontSize: 14)),
                  ],
                ),
              ),
              IconButton(
                tooltip: CantoStrings.songOptions.of(context),
                icon: Icon(Icons.more_horiz_rounded, color: look.ink),
                onPressed: () => widget.onMenu(song),
              ),
              const SizedBox(width: 4),
              CantoNow(
                builder: (context, now) => CantoPlaying(builder: (context, playing) {
                  final here = now?.id == song.id;
                  final pause = here && playing;
                  return CantoRound(
                    icon: pause ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    label: (pause ? CantoStrings.pause : CantoStrings.play).of(context),
                    onTap: () => here ? cantoTogglePlay(context) : widget.onPlay(song),
                  );
                }),
              ),
              const SizedBox(width: 6),
            ],
          ),
        ),
        Row(
          children: [
            if (arrows)
              IconButton(
                  tooltip: CantoStrings.previous.of(context),
                  icon: Icon(Icons.chevron_left_rounded, color: look.ink),
                  onPressed: _front > 0 ? () => _go(_front - 1) : null),
            Expanded(child: _Ruler(songs: widget.songs, front: _front, look: look, gutter: arrows ? 4 : kCantoGutter, onPick: (i, drag) => drag ? _page.value = i.toDouble() : _go(i))),
            if (arrows)
              IconButton(
                  tooltip: CantoStrings.next.of(context),
                  icon: Icon(Icons.chevron_right_rounded, color: look.ink),
                  onPressed: _front < _last ? () => _go(_front + 1) : null),
          ],
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _stack(CantoLook look, double size, double width) {
    final page = _page.value;
    final first = math.max(0, page.floor());
    return ClipRect(
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (var k = math.min(_last, first + 3); k >= first; k--)
            if (k - page > -1)
              Builder(
                key: ValueKey(widget.songs[k].id),
                builder: (context) {
                  final d = k - page;
                  final s = widget.songs[k];
                  final gone = d < 0 ? -d : 0.0;
                  final depth = math.max(0.0, d);
                  return Transform.translate(
                    offset: Offset(-gone * width, 16 - depth * 16 + gone * 24),
                    child: Transform.rotate(
                      angle: -gone * .09,
                      child: Transform.scale(
                        alignment: Alignment.topCenter,
                        scale: math.max(.7, 1 - depth * .055),
                        child: Opacity(
                          opacity: (3 - depth).clamp(0.0, 1.0),
                          child: Semantics(
                            button: k == _front,
                            excludeSemantics: k != _front,
                            label: '${CantoStrings.play.of(context)}: ${s.title}',
                            child: GestureDetector(
                              onTap: () => k == _front ? widget.onPlay(s) : _go(k),
                              onLongPress: () => widget.onMenu(s),
                              onSecondaryTap: () => widget.onMenu(s),
                              child: DecoratedBox(
                                decoration: BoxDecoration(border: Border(top: BorderSide(color: look.wall.wall, width: 2))),
                                child: RepaintBoundary(child: CantoCover.item(SpineItem.of(s), size: size, look: look)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
        ],
      ),
    );
  }
}

class _Ruler extends StatelessWidget {
  final List<Song> songs;
  final int front;
  final CantoLook look;
  final double gutter;
  final void Function(int index, bool dragging) onPick;
  const _Ruler({required this.songs, required this.front, required this.look, required this.gutter, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final seconds = [for (final s in songs) s.duration];
    return Semantics(
      slider: true,
      label: CantoStrings.jumpAlong.of(context),
      value: CantoStrings.ruler.of(context, {'n': front + 1, 'total': songs.length}),
      increasedValue: CantoStrings.ruler.of(context, {'n': math.min(songs.length, front + 2), 'total': songs.length}),
      decreasedValue: CantoStrings.ruler.of(context, {'n': math.max(1, front), 'total': songs.length}),
      onIncrease: () => onPick(math.min(songs.length - 1, front + 1), false),
      onDecrease: () => onPick(math.max(0, front - 1), false),
      child: LayoutBuilder(
        builder: (context, box) {
          int at(Offset p) => indexAtFraction(seconds, (p.dx - gutter) / math.max(1, box.maxWidth - gutter * 2));
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => onPick(at(d.localPosition), false),
            onHorizontalDragUpdate: (d) => onPick(at(d.localPosition), true),
            child: SizedBox(
              height: 52,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _RulerPainter(seconds, front, look.bar, look.ink))),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  final List<int> seconds;
  final int front;
  final Color bar, ink;
  _RulerPainter(this.seconds, this.front, this.bar, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final total = seconds.fold<int>(0, (a, b) => a + math.max(1, b));
    final gap = seconds.length > size.width / 5 ? 0.0 : 2.0;
    final p = Paint();
    var x = 0.0;
    Rect? marked;
    for (final (i, s) in seconds.indexed) {
      final w = size.width * math.max(1, s) / total;
      if (i == front) {
        marked = Rect.fromLTRB(x, 12, x + math.max(4, w - gap), 36);
      } else {
        canvas.drawRect(Rect.fromLTRB(x, 26, x + math.max(.5, w - gap), 36), p..color = bar);
      }
      x += w;
    }
    if (marked != null) canvas.drawRect(marked, p..color = ink);
  }

  @override
  bool shouldRepaint(_RulerPainter old) => old.front != front || old.bar != bar || old.seconds.length != seconds.length;
}
