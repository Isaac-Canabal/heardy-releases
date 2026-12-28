import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/music_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../screens/history_screen.dart';
import '../../screens/mixes_screen.dart';
import '../../screens/notifications_screen.dart';
import '../../screens/now_playing_route.dart';
import '../../screens/search_screen.dart';
import '../../screens/smart_lists_screen.dart';
import '../../services/audio_player_handler.dart';
import '../../services/desktop_title_bar.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/playlist_actions.dart';
import '../skin_page.dart';
import 'canto_lettering.dart';
import 'canto_options.dart';
import 'canto_player.dart';
import 'canto_strings.dart';
import 'canto_widgets.dart';

/// Móvil: el contenido y, abajo, Estante | lo que suena | Traer.
class CantoMobileShell extends StatelessWidget {
  final SkinShell shell;
  final Widget content;
  const CantoMobileShell({super.key, required this.shell, required this.content});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final dense = !look.calm;
    return Scaffold(
      backgroundColor: look.wall.wall,
      body: content,
      bottomNavigationBar: GuideTarget(
        GuideTargetId.navigation,
        child: Material(
          color: dense ? look.wall.paper : look.wall.wall,
          child: DecoratedBox(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: look.line))),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Tab(
                        label: CantoStrings.shelf.of(context),
                        icon: (c) => CantoBooksIcon(color: c, filled: shell.page == SkinPage.home),
                        selected: shell.page == SkinPage.home,
                        onTap: () => shell.selectPage(SkinPage.home),
                      ),
                      Expanded(child: _InHand(onOpen: shell.openNowPlaying)),
                      _Tab(
                        label: CantoStrings.bring.of(context),
                        icon: (c) => Badge(
                          isLabelVisible: shell.badgeOf(SkinPage.add) > 0,
                          label: Text('${shell.badgeOf(SkinPage.add)}'),
                          child: Icon(Icons.add_rounded, color: c, size: 26),
                        ),
                        selected: shell.page == SkinPage.add,
                        onTap: () => shell.selectPage(SkinPage.add),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final String label;
  final Widget Function(Color color) icon;
  final bool selected;
  final VoidCallback onTap;
  const _Tab({required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final color = selected ? look.ink : look.ink2;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 76,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon(color),
              const SizedBox(height: 5),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                  style: TextStyle(color: color, fontSize: 12, fontWeight: selected ? FontWeight.w800 : FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lo que suena: una ficha de papel con el lomo en el color de acento.
class _InHand extends StatelessWidget {
  final VoidCallback onOpen;
  final bool withNext;
  const _InHand({required this.onOpen, this.withNext = false});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    return CantoNow(
      builder: (context, item) => Material(
        color: look.paper,
        child: InkWell(
          key: const Key('canto_in_hand'),
          onTap: onOpen,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Stack(
              children: [
                Positioned(left: 0, top: 0, bottom: 0, width: 8, child: ColoredBox(color: item == null ? look.barSoft : look.pop)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 2, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item?.title ?? CantoStrings.nothingPlaying.of(context),
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.wall.onPaper, fontSize: 15, fontWeight: FontWeight.w700)),
                            Text(
                                item == null
                                    ? CantoStrings.nothingPlayingHint.of(context)
                                    : item.artist ?? AppLocalizations.of(context)!.commonUnknownArtist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: look.wall.onPaper, fontSize: 12.5)),
                          ],
                        ),
                      ),
                      if (item != null)
                        CantoPlaying(
                          builder: (context, playing) => IconButton(
                            tooltip: (playing ? CantoStrings.pause : CantoStrings.play).of(context),
                            icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: look.wall.onPaper, size: 28),
                            onPressed: () => cantoTogglePlay(context),
                          ),
                        ),
                      if (item != null && withNext)
                        IconButton(
                          tooltip: CantoStrings.next.of(context),
                          icon: Icon(Icons.skip_next_rounded, color: look.wall.onPaper, size: 28),
                          onPressed: () => context.read<AudioPlayerHandler>().skipToNext(),
                        ),
                    ],
                  ),
                ),
                if (item != null) Positioned(left: 8, right: 0, bottom: 0, height: 3, child: _ThinProgress(item: item, color: look.pop)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThinProgress extends StatelessWidget {
  final MediaItem item;
  final Color color;
  const _ThinProgress({required this.item, required this.color});

  @override
  Widget build(BuildContext context) {
    final player = context.read<AudioPlayerHandler>().player;
    final total = item.duration?.inMilliseconds ?? 0;
    return RepaintBoundary(
      child: StreamBuilder<Duration>(
        stream: player.positionStream,
        initialData: player.position,
        builder: (context, s) => FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: total <= 0 ? 0 : ((s.data ?? Duration.zero).inMilliseconds / total).clamp(0.0, 1.0),
          child: ColoredBox(color: color),
        ),
      ),
    );
  }
}

/// El de las rutas empujadas (una playlist, la búsqueda, un artista…).
class CantoMiniPlayer extends StatelessWidget {
  const CantoMiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    return CantoNow(
      builder: (context, item) {
        if (item == null) return const SizedBox.shrink();
        return DecoratedBox(
          decoration: BoxDecoration(color: look.wall.wall, border: Border(top: BorderSide(color: look.line))),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: _InHand(
              withNext: true,
              onOpen: () {
                final shell = SkinShellScope.maybeOf(context);
                shell == null ? Navigator.of(context).push(nowPlayingRoute()) : shell.openNowPlaying();
              },
            ),
          ),
        );
      },
    );
  }
}

/// Escritorio: índice a la izquierda, la estantería en medio y la canción en la
/// mano fija a la derecha.
class CantoDesktopShell extends StatelessWidget {
  final SkinShell shell;
  final Widget content;
  const CantoDesktopShell({super.key, required this.shell, required this.content});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: look.wall.wall,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: width < 1180 ? 196 : 232, child: _Index(shell: shell)),
          VerticalDivider(width: 1, thickness: 1, color: look.line),
          Expanded(child: ClipRect(child: content)),
          VerticalDivider(width: 1, thickness: 1, color: look.line),
          SizedBox(width: (width * .27).clamp(300.0, 420.0), child: const CantoPlayer(embedded: true)),
        ],
      ),
    );
  }
}

class _Index extends StatelessWidget {
  final SkinShell shell;
  const _Index({required this.shell});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    final playlists = context.watch<MusicProvider>().playlists;
    final unread = context.select<NotificationsProvider, int>((n) => n.unreadCount);
    void push(Widget Function() build) => shell.push(MaterialPageRoute<void>(builder: (_) => build()));
    Widget page(SkinPage p, String label, IconData icon) => _Entry(
          label: label,
          icon: Icon(icon, size: 20),
          badge: shell.badgeOf(p),
          selected: shell.page == p,
          onTap: () => shell.selectPage(p),
        );
    return Material(
      color: look.calm ? look.wall.wall : look.wall.paper,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: GuideTarget(
                    GuideTargetId.navigation,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Entry(
                            label: CantoStrings.shelf.of(context),
                            iconBuilder: (c) => CantoBooksIcon(color: c, size: 20),
                            selected: shell.page == SkinPage.home,
                            onTap: () => shell.selectPage(SkinPage.home),
                          ),
                          page(SkinPage.add, CantoStrings.bring.of(context), Icons.add_rounded),
                          page(SkinPage.explore, CantoStrings.explore.of(context), Icons.explore_outlined),
                          page(SkinPage.inbox, l10n.navInbox, Icons.inbox_outlined),
                          page(SkinPage.statistics, CantoStrings.statistics.of(context), Icons.bar_chart_rounded),
                          _Entry(label: l10n.searchTitle, icon: const Icon(Icons.search_rounded, size: 20), onTap: () => shell.push(SearchScreen.route())),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(l10n.homeTitle,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink2, fontSize: 13, fontWeight: FontWeight.w600)),
                        ),
                        GuideTarget(
                          GuideTargetId.newPlaylist,
                          child: IconButton(
                            key: const Key('home_new_playlist'),
                            tooltip: l10n.homeNewPlaylistTitle,
                            icon: Icon(Icons.add_rounded, color: look.ink, size: 20),
                            onPressed: () => createPlaylistFlow(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: playlists.length,
                  itemBuilder: (context, i) => _Entry(
                    label: playlists[i].name,
                    tooltip: playlists[i].name,
                    compact: true,
                    onTap: () => shell.openPlaylist(playlists[i].id),
                    onMenu: () => showCantoActions(context, title: playlists[i].name, actions: [
                      cantoAction(Icons.play_arrow_rounded, CantoStrings.play.of(context), () => playWholePlaylist(context, playlists[i])),
                      cantoAction(Icons.edit_outlined, l10n.commonRename, () => showRenamePlaylist(context, playlists[i])),
                      cantoAction(Icons.delete_outline_rounded, l10n.commonDelete, () => confirmDeletePlaylist(context, playlists[i])),
                    ]),
                  ),
                ),
              ],
            ),
          ),
          Container(height: 1, color: look.line),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Wrap(
              alignment: WrapAlignment.center,
              children: [
                GuideTarget(
                  GuideTargetId.smartLists,
                  child: IconButton(
                      tooltip: l10n.smartListsTitle, icon: Icon(Icons.auto_awesome_outlined, color: look.ink2, size: 20), onPressed: () => push(() => const SmartListsScreen())),
                ),
                IconButton(tooltip: l10n.mixesTitle, icon: Icon(Icons.graphic_eq_rounded, color: look.ink2, size: 20), onPressed: () => shell.push(MixesScreen.route())),
                IconButton(tooltip: l10n.historyTitle, icon: Icon(Icons.history_rounded, color: look.ink2, size: 20), onPressed: () => push(() => const HistoryScreen())),
                GuideTarget(
                  GuideTargetId.friends,
                  child: IconButton(tooltip: l10n.friendsTitle, icon: Icon(Icons.people_outline_rounded, color: look.ink2, size: 20), onPressed: () => openFriends(context)),
                ),
              ],
            ),
          ),
          _Entry(
            label: l10n.notificationsTitle,
            icon: const Icon(Icons.notifications_none_rounded, size: 20),
            badge: unread,
            onTap: () => push(() => const NotificationsScreen()),
          ),
          page(SkinPage.settings, l10n.settingsTitle, Icons.settings_outlined),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Una entrada del índice; la activa es un lomo tumbado.
class _Entry extends StatelessWidget {
  final String label;
  final String? tooltip;
  final Widget? icon;
  final Widget Function(Color color)? iconBuilder;
  final bool selected, compact;
  final int badge;
  final VoidCallback onTap;
  final VoidCallback? onMenu;
  const _Entry(
      {required this.label, this.tooltip, this.icon, this.iconBuilder, this.selected = false, this.compact = false, this.badge = 0, required this.onTap, this.onMenu});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final (fill, ink) = selected ? (look.ink, look.wall.wall) : (Colors.transparent, look.ink);
    final entry = Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: fill,
        child: InkWell(
          onTap: onTap,
          onLongPress: onMenu,
          onSecondaryTap: onMenu,
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 40 : 44),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                if (icon != null || iconBuilder != null) ...[
                  IconTheme.merge(data: IconThemeData(color: ink), child: icon ?? iconBuilder!(ink)),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: ink, fontSize: compact ? 14 : 15, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
                ),
                if (badge > 0) Text('$badge', style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? entry : Tooltip(message: tooltip, waitDuration: const Duration(milliseconds: 700), triggerMode: TooltipTriggerMode.manual, child: entry);
  }
}

/// La barra de la ventana, del color de la pared.
class CantoTitleBar extends StatefulWidget {
  const CantoTitleBar({super.key});

  @override
  State<CantoTitleBar> createState() => _CantoTitleBarState();
}

class _CantoTitleBarState extends State<CantoTitleBar> with WindowListener {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.isMaximized().then((v) {
      if (mounted && v != _maximized) setState(() => _maximized = v);
    });
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() => setState(() => _maximized = true);
  @override
  void onWindowUnmaximize() => setState(() => _maximized = false);

  void _run(WindowCaptionAction action) {
    switch (action) {
      case WindowCaptionAction.minimize:
        windowManager.minimize();
      case WindowCaptionAction.maximize:
        windowManager.maximize();
      case WindowCaptionAction.restore:
        windowManager.unmaximize();
      case WindowCaptionAction.close:
        windowManager.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final spec = desktopTitleBarFor(maximized: _maximized);
    final bar = Material(
      color: look.wall.wall,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: look.line))),
        child: SizedBox(
          height: spec.height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onPanStart: (_) => windowManager.startDragging(),
                  onDoubleTap: () => _run(titleBarDoubleClickAction(maximized: _maximized)),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Row(
                      children: [
                        CantoBooksIcon(color: look.ink, size: 18, filled: true),
                        const SizedBox(width: 10),
                        Text('Heardy', textScaler: TextScaler.noScaling, style: CantoLettering.heading(look, 15)),
                      ],
                    ),
                  ),
                ),
              ),
              for (final action in spec.buttons) _Caption(action: action, look: look, onTap: () => _run(action)),
            ],
          ),
        ),
      ),
    );
    if (spec.resizeEdge == 0) return bar;
    // Alto acotado: `DragToResizeArea` lleva dentro una columna con `Expanded`.
    return SizedBox(
      height: spec.height,
      child: DragToResizeArea(
        resizeEdgeSize: spec.resizeEdge,
        enableResizeEdges: const [ResizeEdge.topLeft, ResizeEdge.top, ResizeEdge.topRight],
        child: bar,
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  final WindowCaptionAction action;
  final CantoLook look;
  final VoidCallback onTap;
  const _Caption({required this.action, required this.look, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final close = action == WindowCaptionAction.close;
    return InkWell(
      onTap: onTap,
      canRequestFocus: false,
      hoverColor: close ? look.pop : look.barSoft,
      child: SizedBox(
        width: windowCaptionButtonWidth,
        child: Icon(
          switch (action) {
            WindowCaptionAction.minimize => Icons.remove_rounded,
            WindowCaptionAction.maximize => Icons.crop_square_rounded,
            WindowCaptionAction.restore => Icons.filter_none_rounded,
            WindowCaptionAction.close => Icons.close_rounded,
          },
          size: action == WindowCaptionAction.restore ? 13 : 16,
          color: look.ink,
        ),
      ),
    );
  }
}
