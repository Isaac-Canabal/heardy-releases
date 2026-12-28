import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/playlist.dart';
import '../../providers/music_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../screens/history_screen.dart';
import '../../screens/notifications_screen.dart';
import '../../screens/smart_lists_screen.dart';
import '../../services/playlist_filter_logic.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/listening_today_link.dart';
import '../../widgets/playlist_actions.dart';
import '../skin_page.dart';
import 'bastidor_strings.dart';
import 'rack_folder.dart';
import 'rack_gauges.dart';
import 'rack_kit.dart';
import 'rack_look.dart';
import 'rack_now.dart';

/// Las playlists como carpetas de lomos. Es la sección de inicio del móvil y, en
/// el escritorio, la columna de la izquierda ([rail]).
class FoldersPage extends StatefulWidget {
  final bool rail;

  /// La carpeta abierta en el escritorio.
  final String? openId;
  const FoldersPage({super.key, this.rail = false, this.openId});

  @override
  State<FoldersPage> createState() => _FoldersPageState();
}

class _FoldersPageState extends State<FoldersPage> {
  final _search = TextEditingController();
  bool _searching = false;
  PlaylistKindFilter _kind = PlaylistKindFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggleSearch() => setState(() {
        _searching = !_searching;
        if (!_searching) _search.clear();
      });

  Future<void> _pickKind(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final kind = await showRackMenu<PlaylistKindFilter>(
      context,
      [
        (PlaylistKindFilter.all, Icons.folder_sharp, l10n.homeFilterAll),
        (PlaylistKindFilter.downloaded, Icons.download_done_sharp, l10n.homeFilterDownloaded),
        (PlaylistKindFilter.notDownloaded, Icons.cloud_queue_sharp, l10n.homeFilterNotDownloaded),
      ],
      selected: _kind,
    );
    if (kind != null && mounted) setState(() => _kind = kind);
  }

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    final music = context.watch<MusicProvider>();
    final folders = filterHomePlaylists(music.playlists, _kind, _search.text.trim().toLowerCase());
    if (!widget.rail && music.pendingTidyNotice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final moved = this.context.read<MusicProvider>().takeTidyNotice();
        if (moved == null) return;
        ScaffoldMessenger.of(this.context).showSnackBar(SnackBar(content: Text(l10n.libraryTidySummarySnack(moved))));
      });
    }
    final actions = [
      RackKey(
        icon: _searching ? Icons.close_sharp : Icons.search_sharp,
        tooltip: l10n.homeSearchHint,
        height: 44,
        on: _searching,
        padding: EdgeInsets.zero,
        onPressed: _toggleSearch,
      ),
      if (!widget.rail)
        Builder(
          builder: (context) => RackKey(
            key: const Key('home_filter_menu'),
            icon: Icons.filter_list_sharp,
            tooltip: BastidorStrings.filter.of(context),
            height: 44,
            on: _kind != PlaylistKindFilter.all,
            padding: EdgeInsets.zero,
            onPressed: () => _pickKind(context),
          ),
        ),
      GuideTarget(
        GuideTargetId.newPlaylist,
        child: RackKey(
          key: const Key('home_new_playlist'),
          icon: Icons.create_new_folder_sharp,
          tooltip: l10n.homeNewPlaylistTitle,
          height: 44,
          padding: EdgeInsets.zero,
          onPressed: () => createPlaylistFlow(context),
        ),
      ),
    ];
    final head = [
      if (!widget.rail) RackHeader(title: BastidorStrings.folders.of(context), actions: actions),
      if (widget.rail)
        Padding(
          padding: EdgeInsets.fromLTRB(look.margin, 0, look.margin, 6),
          child: Row(children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(BastidorStrings.folders.of(context), style: RackType.title(look.paint.ink, size: 20)),
              ),
            ),
            for (final a in actions) ...[const SizedBox(width: 4), a],
          ]),
        ),
      if (_searching)
        Padding(
          padding: EdgeInsets.fromLTRB(look.margin, 0, look.margin, look.gap + 2),
          child: RackField(
            controller: _search,
            hint: l10n.homeSearchHint,
            autofocus: true,
            clearTooltip: BastidorStrings.clear.of(context),
            onChanged: (_) => setState(() {}),
          ),
        ),
    ];
    Widget empty() => music.playlists.isEmpty
        ? RackNotice(
            icon: Icons.folder_open_sharp,
            title: l10n.homeEmptyTitle,
            body: l10n.homeEmptyBody,
            actions: [
              RackKey(
                icon: Icons.create_new_folder_sharp,
                label: l10n.homeNewPlaylistTitle,
                primary: true,
                onPressed: () => createPlaylistFlow(context),
              ),
            ],
          )
        : RackNotice(icon: Icons.search_off_sharp, title: l10n.homeFilterNoMatches);
    final list = CustomScrollView(slivers: [
      if (!widget.rail && !_searching)
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: look.margin),
          sliver: SliverToBoxAdapter(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const RackShortcuts(),
              SizedBox(height: look.gap),
              const _InboxPlate(),
              SizedBox(height: look.gap),
            ]),
          ),
        ),
      if (folders.isEmpty)
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: look.margin),
          sliver: SliverToBoxAdapter(child: GuideTarget(GuideTargetId.playlistList, child: empty())),
        )
      else
        SliverPadding(
          padding: EdgeInsets.fromLTRB(look.margin, 0, look.margin, look.margin + 8),
          sliver: SliverList.separated(
            itemCount: folders.length,
            separatorBuilder: (_, __) => SizedBox(height: look.gap),
            itemBuilder: (context, i) {
              final row = widget.rail || look.shelf == RackShelf.list;
              final card = row
                  ? _FolderRow(folders[i], open: folders[i].id == widget.openId, rail: widget.rail)
                  : _FolderPlate(folders[i], first: i == 0);
              return i == 0 ? GuideTarget(GuideTargetId.playlistList, child: card) : card;
            },
          ),
        ),
    ]);
    final column = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...head, Expanded(child: list)]);
    return widget.rail ? column : SafeArea(bottom: false, child: column);
  }
}

/// Las cinco teclas de arriba: avisos, amigos, historial, listas y escucha.
class RackShortcuts extends StatelessWidget {
  const RackShortcuts({super.key});

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final p = look.paint;
    final unread = context.watch<NotificationsProvider>().unreadCount;
    void push(Widget screen) {
      final route = MaterialPageRoute<void>(builder: (_) => screen);
      final shell = SkinShellScope.maybeOf(context);
      shell == null ? Navigator.of(context).push(route) : shell.push(route);
    }

    Widget key(IconData icon, String name, VoidCallback tap, {Key? key, int badge = 0}) => RackKey(
          key: key,
          icon: icon,
          label: look.showLabels ? name : null,
          tooltip: badge > 0 ? '$name ($badge)' : name,
          vertical: true,
          iconSize: 21,
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 2),
          face: badge == 0
              ? null
              : Badge(
                  label: Text('$badge'),
                  backgroundColor: p.signal,
                  textColor: p.onSignal,
                  child: Icon(icon, size: 21, color: look.keys == RackKeys.flat ? p.ink : p.keyInk),
                ),
          onPressed: tap,
        );
    final keys = [
      key(Icons.notifications_sharp, BastidorStrings.notices.of(context), () => push(const NotificationsScreen()),
          badge: unread),
      GuideTarget(
        GuideTargetId.friends,
        child: key(Icons.people_alt_sharp, BastidorStrings.friends.of(context), () => openFriends(context)),
      ),
      key(Icons.history_sharp, BastidorStrings.history.of(context), () => push(const HistoryScreen())),
      GuideTarget(
        GuideTargetId.smartLists,
        child: key(Icons.auto_awesome_sharp, BastidorStrings.smartLists.of(context),
            () => push(const SmartListsScreen())),
      ),
      key(Icons.bar_chart_sharp, BastidorStrings.listened.of(context), () => openStatistics(context),
          key: const Key('home_statistics_link')),
    ];
    return GuideTarget(
      GuideTargetId.skin2,
      child: Row(children: [
        for (final (i, k) in keys.indexed) ...[if (i > 0) const SizedBox(width: 5), Expanded(child: k)],
      ]),
    );
  }
}

class _InboxPlate extends StatelessWidget {
  const _InboxPlate();

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final count = context.select<MusicProvider, int>((m) => m.inboxCount);
    return RackPanel(
      sheet: RackSheet.well,
      child: Semantics(
        button: true,
        child: InkWell(
          key: const Key('bastidor_inbox'),
          onTap: () => SkinShellScope.maybeOf(context)?.selectPage(SkinPage.inbox),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(children: [
                if (count > 0) ...[
                  Text('$count', style: RackType.digits(p.lamp, size: 30, weight: FontWeight.w700)),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(BastidorStrings.inbox.of(context), style: RackType.row(p.wellInk, size: 17)),
                    Text((count > 0 ? BastidorStrings.inboxWaiting : BastidorStrings.inboxClear).of(context),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.body(p.wellInk2, size: 13)),
                  ]),
                ),
                Icon(Icons.chevron_right_sharp, color: p.wellInk2),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

void _openFolder(BuildContext context, Playlist playlist) {
  final shell = SkinShellScope.maybeOf(context);
  shell == null
      ? Navigator.of(context).pushNamed('/playlist', arguments: playlist.id)
      : shell.openPlaylist(playlist.id);
}

class _FolderMenu extends StatelessWidget {
  final Playlist playlist;
  final Color color;
  const _FolderMenu(this.playlist, this.color);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Builder(
      builder: (context) => IconButton(
        key: Key('bastidor_folder_menu_${playlist.id}'),
        tooltip: '${BastidorStrings.more.of(context)}: ${playlist.name}',
        icon: Icon(Icons.more_vert_sharp, color: color, size: 22),
        onPressed: () async {
          final action = await showRackMenu<String>(context, [
            ('rename', Icons.edit_sharp, l10n.commonRename),
            ('delete', Icons.delete_outline_sharp, l10n.commonDelete),
          ]);
          if (!context.mounted) return;
          if (action == 'rename') showRenamePlaylist(context, playlist);
          if (action == 'delete') await confirmDeletePlaylist(context, playlist);
        },
      ),
    );
  }
}

String _summary(BuildContext context, Playlist playlist, FolderContents? contents) {
  if (contents == null) return '';
  final count = songsLabel(context, contents.spines.length);
  final online = playlist.isOnline ? '${AppLocalizations.of(context)!.onlinePlaylistBadge} · ' : '';
  return '$online$count';
}

/// La placa: rótulo claro, tira de lomos y la tecla de reproducir.
class _FolderPlate extends StatelessWidget {
  final Playlist playlist;
  final bool first;
  const _FolderPlate(this.playlist, {required this.first});

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    return RackPanel(
      padding: const EdgeInsets.all(6),
      child: FolderBuilder(
        playlist: playlist,
        builder: (context, contents) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ColoredBox(
            color: p.label,
            child: Row(children: [
              Expanded(
                child: Semantics(
                  button: true,
                  child: InkWell(
                    onTap: () => _openFolder(context, playlist),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                        child: Row(children: [
                          Expanded(
                            child: Text(playlist.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: RackType.title(p.onLabel, size: 22)),
                          ),
                          const SizedBox(width: 10),
                          Text(_summary(context, playlist, contents),
                              style: RackType.body(p.onLabel.withValues(alpha: .78), size: 13)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
              _FolderMenu(playlist, p.onLabel),
            ]),
          ),
          const SizedBox(height: 6),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: GestureDetector(
                onTap: () => _openFolder(context, playlist),
                child: ExcludeSemantics(
                  child: NowBuilder(
                    builder: (context, _, item) =>
                        SpineStrip(spines: contents?.spines ?? const [], playingId: item?.id, height: 54),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(width: 56, child: _FolderPlay(playlist, contents, primary: first, height: 54)),
          ]),
        ]),
      ),
    );
  }
}

/// Reproduce la carpeta; si ya es la que suena, pausa y reanuda.
class _FolderPlay extends StatelessWidget {
  final Playlist playlist;
  final FolderContents? contents;
  final bool primary;
  final double height;
  const _FolderPlay(this.playlist, this.contents, {this.primary = false, this.height = 46});

  @override
  Widget build(BuildContext context) => NowBuilder(
        builder: (context, handler, item) {
          final mine = item?.extras?['playlist_id'] == playlist.id;
          return PlaybackBuilder(builder: (context, state) {
            final playing = mine && state.playing;
            return RackKey(
              icon: playing ? Icons.pause_sharp : Icons.play_arrow_sharp,
              tooltip: '${(playing ? BastidorStrings.pause : BastidorStrings.play).of(context)}: ${playlist.name}',
              primary: primary || mine,
              height: height,
              iconSize: 26,
              padding: EdgeInsets.zero,
              onPressed: contents?.spines.isEmpty ?? true
                  ? null
                  : () => mine
                      ? (state.playing ? handler.pause() : handler.play())
                      : playWholePlaylist(context, playlist),
            );
          });
        },
      );
}

/// La versión de una línea: archivero en el móvil, columna en el escritorio.
class _FolderRow extends StatelessWidget {
  final Playlist playlist;
  final bool open, rail;
  const _FolderRow(this.playlist, {required this.open, required this.rail});

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final ink = open ? p.wellInk : p.ink;
    final ink2 = open ? p.wellInk2 : p.ink2;
    return RackPanel(
      sheet: open ? RackSheet.well : RackSheet.plate,
      child: FolderBuilder(
        playlist: playlist,
        builder: (context, contents) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Semantics(
                button: true,
                selected: open,
                child: InkWell(
                  key: Key('bastidor_folder_${playlist.id}'),
                  onTap: () => _openFolder(context, playlist),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: rail ? 52 : 60),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                      child: Row(children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(playlist.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: RackType.row(ink, size: rail ? 16 : 18)),
                              Text(_summary(context, playlist, contents),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: RackType.body(ink2, size: 12.5)),
                            ],
                          ),
                        ),
                        if (!rail) ...[
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 84,
                            child: NowBuilder(
                              builder: (context, _, item) => SpineStrip(
                                  spines: contents?.spines ?? const [], playingId: item?.id, height: 44),
                            ),
                          ),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
            ),
            if (!rail) SizedBox(width: 48, child: _FolderPlay(playlist, contents)),
            _FolderMenu(playlist, ink),
          ]),
          if (rail)
            NowBuilder(
              builder: (context, _, item) =>
                  SpineStrip(spines: contents?.spines ?? const [], playingId: item?.id, height: 14),
            ),
        ]),
      ),
    );
  }
}
