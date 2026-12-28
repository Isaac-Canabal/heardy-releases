import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/playlist.dart';
import '../../providers/music_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../screens/history_screen.dart';
import '../../screens/mixes_screen.dart';
import '../../screens/notifications_screen.dart';
import '../../screens/online_playlist_detail_screen.dart';
import '../../screens/search_screen.dart';
import '../../screens/smart_lists_screen.dart';
import '../../services/audio_player_handler.dart';
import '../../services/database_helper.dart';
import '../../services/playlist_filter_logic.dart';
import '../../services/playlist_queue_logic.dart';
import '../../services/statistics_service.dart' show formatListenTime;
import '../../widgets/guide_target.dart';
import '../../widgets/listening_today_link.dart';
import '../../widgets/playlist_actions.dart';
import '../skin_page.dart';
import 'canto_lettering.dart';
import 'canto_logic.dart';
import 'canto_options.dart';
import 'canto_shelf.dart';
import 'canto_strings.dart';
import 'canto_widgets.dart';

/// Reproduce [target] con las canciones de su estante, en el orden en que se ven.
Future<void> playFromShelf(BuildContext context, Playlist playlist, List<SpineItem> items, SpineItem target) async {
  if (playlist.isOnline) {
    return playOnlinePlaylistWithFeedback(context, playlist.id, startVideoId: target.id);
  }
  final handler = context.read<AudioPlayerHandler>();
  final (songs, start) = playlistQueueFor([for (final s in items) ?s.song], target.song!);
  final media = [
    for (final s in songs)
      MediaItem(
        id: s.id,
        album: playlist.name,
        title: s.title,
        artist: s.artist,
        duration: Duration(seconds: s.duration),
        artUri: s.artPath.isNotEmpty ? Uri.file(s.artPath) : null,
        extras: {'filePath': s.playablePath, 'artPath': s.artPath, 'playlist_id': playlist.id},
      ),
  ];
  await handler.playPlaylist(media, media[start].id);
}

/// La biblioteca: un estante por playlist.
class CantoHome extends StatefulWidget {
  const CantoHome({super.key});

  @override
  State<CantoHome> createState() => _CantoHomeState();
}

class _CantoHomeState extends State<CantoHome> {
  Map<String, int> _plays = const {};
  bool _loadedPlays = false;

  Future<void> _loadPlays() async {
    final stats = await DatabaseHelper.instance.getSongPlayStats();
    if (mounted) setState(() => _plays = {for (final s in stats) if (s.playCount > 0) s.song.id: s.playCount});
  }

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    if (look.needsPlays && !_loadedPlays) {
      _loadedPlays = true;
      unawaited(_loadPlays());
    }
    final music = context.watch<MusicProvider>();
    if (music.pendingTidyNotice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final moved = context.read<MusicProvider>().takeTidyNotice();
        if (moved == null) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.libraryTidySummarySnack(moved))));
      });
    }
    final playlists = music.playlists;
    final shell = SkinShellScope.maybeOf(context);
    final desktop = shell?.isDesktop ?? false;
    final metrics = SpineMetrics(look, _plays, scale: desktop ? 1.12 : 1);
    final loose = music.inboxCount;
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          if (!desktop) const SliverToBoxAdapter(child: _HomeHeader()),
          SliverToBoxAdapter(child: _Today(desktop: desktop)),
          if (!look.calm && loose > 0) SliverToBoxAdapter(child: _Loose(count: loose, look: look)),
          if (playlists.isEmpty)
            SliverToBoxAdapter(
              child: GuideTarget(
                GuideTargetId.playlistList,
                child: Padding(
                  padding: const EdgeInsets.only(top: 30),
                  child: CantoEmpty(
                    title: AppLocalizations.of(context)!.homeEmptyTitle,
                    body: AppLocalizations.of(context)!.homeEmptyBody,
                    action: Wrap(spacing: 10, runSpacing: 10, children: [
                      CantoButton(AppLocalizations.of(context)!.homeNewPlaylistTitle, onTap: () => createPlaylistFlow(context)),
                      CantoButton(CantoStrings.bring.of(context), quiet: true, onTap: () => shell?.selectPage(SkinPage.add)),
                    ]),
                  ),
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: playlists.length,
              itemBuilder: (context, i) {
                final shelf = CantoShelf(key: ValueKey(playlists[i].id), playlist: playlists[i], metrics: metrics);
                return i == 0 ? GuideTarget(GuideTargetId.playlistList, child: shelf) : shelf;
              },
            ),
          if (look.calm && loose > 0) SliverToBoxAdapter(child: _Loose(count: loose, look: look)),
          const SliverToBoxAdapter(child: SizedBox(height: 28)),
        ],
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final unread = context.select<NotificationsProvider, int>((n) => n.unreadCount);
    return Padding(
      padding: const EdgeInsets.fromLTRB(kCantoGutter, 8, 10, 0),
      child: Row(
        children: [
          Expanded(child: Semantics(header: true, child: Text('Heardy', style: CantoLettering.heading(look, 25)))),
          IconButton(
            tooltip: AppLocalizations.of(context)!.searchTitle,
            icon: Icon(Icons.search_rounded, color: look.ink, size: 26),
            onPressed: () => Navigator.of(context).push(SearchScreen.route()),
          ),
          GuideTarget(
            GuideTargetId.friends,
            child: GuideTarget(
              GuideTargetId.smartLists,
              child: GuideTarget(
                GuideTargetId.newPlaylist,
                child: IconButton(
                  key: const Key('canto_more'),
                  tooltip: CantoStrings.more.of(context),
                  icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: Icon(Icons.tune_rounded, color: look.ink, size: 26)),
                  onPressed: () => showCantoMore(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Todo lo que no cabe en la barra de tres.
Future<void> showCantoMore(BuildContext context) {
  final l10n = AppLocalizations.of(context)!;
  final shell = SkinShellScope.maybeOf(context);
  final unread = context.read<NotificationsProvider>().unreadCount;
  final inbox = context.read<MusicProvider>().inboxCount;
  void page(Widget Function() build) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => build()));
  return showCantoActions(context, title: CantoStrings.more.of(context), actions: [
    cantoAction(Icons.shelves, CantoStrings.goToShelf.of(context), () => showCantoShelves(context)),
    cantoAction(Icons.add_rounded, l10n.homeNewPlaylistTitle, () => createPlaylistFlow(context)),
    cantoAction(Icons.explore_outlined, CantoStrings.explore.of(context), () => shell?.selectPage(SkinPage.explore)),
    cantoAction(Icons.inbox_outlined, l10n.navInbox, () => shell?.selectPage(SkinPage.inbox), trailing: inbox > 0 ? '$inbox' : null),
    cantoAction(Icons.auto_awesome_outlined, l10n.smartListsTitle, () => page(() => const SmartListsScreen())),
    cantoAction(Icons.graphic_eq_rounded, l10n.mixesTitle, () => Navigator.of(context).push(MixesScreen.route())),
    cantoAction(Icons.bar_chart_rounded, CantoStrings.statistics.of(context), () => openStatistics(context)),
    cantoAction(Icons.history_rounded, l10n.historyTitle, () => page(() => const HistoryScreen())),
    cantoAction(Icons.people_outline_rounded, l10n.friendsTitle, () => openFriends(context)),
    cantoAction(Icons.notifications_none_rounded, l10n.notificationsTitle, () => page(() => const NotificationsScreen()),
        trailing: unread > 0 ? '$unread' : null),
    cantoAction(Icons.settings_outlined, l10n.settingsTitle, () => shell?.selectPage(SkinPage.settings)),
  ]);
}

/// Lista de estantes para saltar a uno cuando hay muchos.
Future<void> showCantoShelves(BuildContext context) {
  final open = SkinShellScope.maybeOf(context);
  final nav = Navigator.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(),
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _ShelfPicker(onOpen: (id) => open != null ? open.openPlaylist(id) : nav.pushNamed('/playlist', arguments: id)),
  );
}

class _ShelfPicker extends StatefulWidget {
  final ValueChanged<String> onOpen;
  const _ShelfPicker({required this.onOpen});

  @override
  State<_ShelfPicker> createState() => _ShelfPickerState();
}

class _ShelfPickerState extends State<_ShelfPicker> {
  String _query = '';
  PlaylistKindFilter _kind = PlaylistKindFilter.all;

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    final all = context.watch<MusicProvider>().playlists;
    final list = filterHomePlaylists(all, _kind, _query);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(kCantoGutter, 16, kCantoGutter, 6),
              child: TextField(
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                style: TextStyle(color: look.ink),
                decoration: InputDecoration(hintText: l10n.homeSearchHint, prefixIcon: Icon(Icons.search_rounded, color: look.ink)),
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (final (kind, label) in [
                    (PlaylistKindFilter.all, l10n.homeFilterAll),
                    (PlaylistKindFilter.downloaded, l10n.homeFilterDownloaded),
                    (PlaylistKindFilter.notDownloaded, l10n.homeFilterNotDownloaded),
                  ])
                    CantoLink(label, selected: _kind == kind, onTap: () => setState(() => _kind = kind)),
                ],
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? Center(child: Text(all.isEmpty ? l10n.homeEmptyTitle : l10n.homeFilterNoMatches, style: TextStyle(color: look.ink2)))
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, i) => InkWell(
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onOpen(list[i].id);
                        },
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 52),
                          padding: const EdgeInsets.symmetric(horizontal: kCantoGutter, vertical: 8),
                          alignment: Alignment.centerLeft,
                          child: Text(list[i].name, maxLines: 2, overflow: TextOverflow.ellipsis, style: CantoLettering.heading(look, 18)),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Today extends StatelessWidget {
  final bool desktop;
  const _Today({required this.desktop});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(kCantoGutter, desktop ? 12 : 2, kCantoGutter, look.calm ? 22 : 10),
      child: GuideTarget(
        GuideTargetId.skin3,
        child: InkWell(
          key: const Key('home_statistics_link'),
          onTap: () => openStatistics(context),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: look.line))),
            child: Row(
              children: [
                Expanded(
                  child: ListeningToday(
                    builder: (context, seconds) => Text.rich(
                      TextSpan(children: [
                        if (seconds != null && seconds > 0) ...[
                          TextSpan(text: formatListenTime(seconds), style: TextStyle(color: look.ink, fontWeight: FontWeight.w700)),
                          TextSpan(text: ' ${CantoStrings.listenedToday.of(context)}'),
                        ] else
                          TextSpan(text: CantoStrings.nothingToday.of(context)),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: look.ink2, fontSize: 15),
                    ),
                  ),
                ),
                Icon(Icons.bar_chart_rounded, color: look.ink2, size: 24, semanticLabel: CantoStrings.statistics.of(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Las canciones sin playlist: tres libros tumbados y cuántas son.
class _Loose extends StatelessWidget {
  final int count;
  final CantoLook look;
  const _Loose({required this.count, required this.look});

  @override
  Widget build(BuildContext context) {
    final dense = !look.calm;
    final color = dense ? look.wall.onBoard : look.ink;
    return Padding(
      padding: EdgeInsets.only(top: dense ? 0 : 4, bottom: dense ? 22 : 8),
      child: Material(
        color: dense ? look.wall.board : Colors.transparent,
        child: InkWell(
          key: const Key('canto_loose'),
          onTap: () => SkinShellScope.maybeOf(context)?.selectPage(SkinPage.inbox),
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: kCantoGutter),
            child: Row(
              children: [
                SizedBox(
                  width: 34,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, w) in const [24.0, 32.0, 27.0].indexed)
                        Container(
                          margin: const EdgeInsets.only(bottom: 2),
                          width: w,
                          height: 6,
                          color: dense ? color.withValues(alpha: 1 - i * .22) : look.softTones[const [2, 3, 1][i]].$1,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(CantoStrings.looseSongs.of(context, {'n': count}),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: 16, fontWeight: dense ? FontWeight.w800 : FontWeight.w500)),
                ),
                Text(CantoStrings.sortOut.of(context), style: TextStyle(color: dense ? color : look.ink2, fontSize: 14)),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, color: dense ? color : look.ink2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// El estante de una playlist. Lee sus canciones al aparecer y otra vez cuando
/// cambia la biblioteca.
class CantoShelf extends StatefulWidget {
  final Playlist playlist;
  final SpineMetrics metrics;
  const CantoShelf({super.key, required this.playlist, required this.metrics});

  @override
  State<CantoShelf> createState() => _CantoShelfState();
}

class _CantoShelfState extends State<CantoShelf> {
  final _row = GlobalKey<CantoShelfRowState>();
  List<SpineItem>? _items;
  List<SpineItem> _shown = const [];
  CantoOrder? _shownOrder;
  int _load = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.watch<MusicProvider>();
    unawaited(_read());
  }

  Future<void> _read() async {
    final generation = ++_load;
    final db = DatabaseHelper.instance;
    final p = widget.playlist;
    final List<SpineItem> items;
    try {
      items = p.isOnline
          ? [for (final t in await db.getRemoteTracksForPlaylist(p.id)) SpineItem.remote(t)]
          : [for (final s in await db.getSongsForPlaylist(p.id)) SpineItem.of(s)];
    } catch (e) {
      debugPrint('Canto: no se pudo leer un estante (${e.runtimeType})');
      return;
    }
    if (!mounted || generation != _load || listEquals(items, _items)) return;
    setState(() {
      _items = items;
      _shownOrder = null;
    });
  }

  void _menu() {
    final l10n = AppLocalizations.of(context)!;
    final p = widget.playlist;
    showCantoActions(context, title: p.name, actions: [
      cantoAction(Icons.play_arrow_rounded, CantoStrings.play.of(context), () => playWholePlaylist(context, p)),
      cantoAction(Icons.shelves, CantoStrings.open.of(context), _open),
      cantoAction(Icons.edit_outlined, l10n.commonRename, () => showRenamePlaylist(context, p)),
      cantoAction(Icons.delete_outline_rounded, l10n.commonDelete, () => confirmDeletePlaylist(context, p)),
    ]);
  }

  void _open() {
    final shell = SkinShellScope.maybeOf(context);
    shell != null ? shell.openPlaylist(widget.playlist.id) : Navigator.pushNamed(context, '/playlist', arguments: widget.playlist.id);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.metrics;
    final look = m.look;
    final p = widget.playlist;
    final items = _items;
    if (items != null && _shownOrder != look.order) {
      _shown = orderSpines(items, look.order);
      _shownOrder = look.order;
    }
    final piles = look.storage == CantoStorage.pilas;
    final rowHeight = piles ? CantoPileRow.height : CantoShelfRow.heightOf(m);
    void play(SpineItem s) => playFromShelf(context, p, _shown, s);
    final Widget row;
    if (items == null) {
      row = SizedBox(height: rowHeight);
    } else if (items.isEmpty) {
      row = _EmptyShelf(look: look, height: _emptyHeight(rowHeight));
    } else {
      row = CantoNow(
        builder: (context, now) => piles
            ? CantoPileRow(items: _shown, metrics: m, shelfId: p.id, playingId: now?.id, onPlay: play, onLongPress: (_) => _open())
            : CantoShelfRow(key: _row, items: _shown, metrics: m, shelfId: p.id, playingId: now?.id, onPlay: play, onLongPress: (_) => _open()),
      );
    }
    final wide = (SkinShellScope.maybeOf(context)?.isDesktop ?? false) && !piles && (items?.length ?? 0) > 6;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        row,
        look.calm ? _calmLabel(look, p, wide) : _board(look, p, items?.length, wide),
        SizedBox(height: look.calm ? 22 : 14),
      ],
    );
  }

  List<Widget> _arrows(Color color) => [
        for (final (d, icon, label) in [(-1, Icons.chevron_left_rounded, CantoStrings.back), (1, Icons.chevron_right_rounded, CantoStrings.forward)])
          IconButton(tooltip: label.of(context), icon: Icon(icon, color: color), onPressed: () => _row.currentState?.step(d)),
      ];

  Widget _calmLabel(CantoLook look, Playlist p, bool arrows) => InkWell(
        onTap: _open,
        onLongPress: _menu,
        onSecondaryTap: _menu,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: EdgeInsets.only(left: kCantoGutter, right: arrows ? 8 : 14),
          child: Row(
            children: [
              Expanded(
                child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: CantoLettering.heading(look, 21)),
              ),
              if (p.isOnline) Padding(padding: const EdgeInsets.only(right: 8), child: Icon(Icons.cloud_outlined, size: 18, color: look.ink2)),
              if (arrows) ..._arrows(look.ink2) else Icon(Icons.chevron_right_rounded, color: look.ink2),
            ],
          ),
        ),
      );

  Widget _board(CantoLook look, Playlist p, int? count, bool arrows) => Material(
        color: look.wall.board,
        child: InkWell(
          onTap: _open,
          onLongPress: _menu,
          onSecondaryTap: _menu,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.only(left: kCantoGutter),
            child: Row(
              children: [
                Expanded(
                  child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: CantoLettering.heading(look, 23, color: look.wall.onBoard)),
                ),
                if (count != null) Text(cantoSongCount(context, count), style: TextStyle(color: look.wall.onBoard, fontSize: 13)),
                if (arrows) ..._arrows(look.wall.onBoard),
                IconButton(
                  tooltip: CantoStrings.play.of(context),
                  icon: Icon(Icons.play_arrow_rounded, color: look.wall.onBoard, size: 28),
                  onPressed: (count ?? 0) == 0 ? null : () => playWholePlaylist(context, p),
                ),
                const SizedBox(width: 6),
              ],
            ),
          ),
        ),
      );
}

/// Un estante vacío ocupa menos: no hay lomos que respetar.
double _emptyHeight(double full) => full < 90 ? full : 90;

class _EmptyShelf extends StatelessWidget {
  final CantoLook look;
  final double height;
  const _EmptyShelf({required this.look, required this.height});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: Column(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.bottomLeft,
                child: InkWell(
                  onTap: () => SkinShellScope.maybeOf(context)?.selectPage(SkinPage.add),
                  child: Container(
                    margin: const EdgeInsets.only(left: kCantoGutter),
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    color: look.softTones[1].$1,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, color: look.softTones[1].$2, size: 20),
                        const SizedBox(width: 8),
                        Flexible(child: Text(CantoStrings.emptyShelf.of(context), style: TextStyle(color: look.softTones[1].$2, fontSize: 14))),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(height: CantoShelfRow.boardHeight, color: look.calm ? look.line : look.wall.board),
          ],
        ),
      );
}
