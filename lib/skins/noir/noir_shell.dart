import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/guide.dart';
import '../../models/now_playing_layout.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/settings_provider.dart';
import '../../screens/heardy_mixer_screen.dart';
import '../../screens/history_screen.dart';
import '../../screens/notifications_screen.dart';
import '../../screens/smart_lists_screen.dart';
import '../../theme/app_theme.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/mini_player.dart';
import '../../widgets/playlist_actions.dart';
import '../skin_page.dart';
import '../skin_strings.dart';
import 'noir_art.dart';
import 'noir_icons.dart';
import 'noir_player.dart';
import 'noir_strings.dart';
import 'noir_style.dart';
import 'noir_widgets.dart';

const kNoirPages = [SkinPage.home, SkinPage.explore, SkinPage.library, SkinPage.statistics];

String noirPageName(BuildContext context, SkinPage page) => switch (page) {
      SkinPage.home => NoirStrings.home.of(context),
      SkinPage.explore => NoirStrings.explore.of(context),
      SkinPage.library => NoirStrings.library.of(context),
      SkinPage.statistics => NoirStrings.statistics.of(context),
      SkinPage.inbox => NoirStrings.inbox.of(context),
      SkinPage.add => NoirStrings.add.of(context),
      SkinPage.settings => NoirStrings.settings.of(context),
      SkinPage.nowPlaying => NoirStrings.record.of(context),
    };

NoirGlyph _glyph(SkinPage page) => switch (page) {
      SkinPage.home => NoirGlyph.home,
      SkinPage.explore => NoirGlyph.explore,
      SkinPage.library => NoirGlyph.library,
      SkinPage.statistics => NoirGlyph.statistics,
      SkinPage.inbox => NoirGlyph.inbox,
      SkinPage.add => NoirGlyph.plus,
      SkinPage.settings => NoirGlyph.settings,
      SkinPage.nowPlaying => NoirGlyph.play,
    };

/// La pestaña que queda marcada: la bandeja vive dentro de Biblioteca.
SkinPage _selected(SkinPage page) => page == SkinPage.inbox ? SkinPage.library : page;

class NoirMobileShell extends StatelessWidget {
  final SkinShell shell;
  final Widget content;
  const NoirMobileShell({super.key, required this.shell, required this.content});

  @override
  Widget build(BuildContext context) {
    // Con el teclado abierto la pantalla es para escribir.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: NoirColors.ground,
      body: content,
      bottomNavigationBar: typing
          ? null
          : ColoredBox(
              color: NoirColors.ground,
              child: SafeArea(
                top: false,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const MiniPlayer(),
                  GuideTarget(
                    GuideTargetId.navigation,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(children: [
                        for (final page in kNoirPages) Expanded(child: _Tab(shell: shell, page: page)),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
    );
  }
}

class _Tab extends StatelessWidget {
  final SkinShell shell;
  final SkinPage page;
  const _Tab({required this.shell, required this.page});

  @override
  Widget build(BuildContext context) {
    final on = _selected(shell.page) == page;
    final look = NoirLook.of(context);
    final badge = page == SkinPage.library ? shell.badgeOf(SkinPage.inbox) : 0;
    final name = noirPageName(context, page);
    return NoirPress(
      key: Key('noir_tab_${page.name}'),
      onTap: () => shell.selectPage(page),
      label: badge > 0 ? '$name, $badge' : name,
      selected: on,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
          _Badged(
            show: badge > 0,
            child: NoirIcon(_glyph(page),
                color: on ? AppTheme.primaryLight : NoirColors.soft, glow: on ? look.glowColor(.7) : null),
          ),
          const SizedBox(height: 6),
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
              style: noirSans(11.5,
                  color: on ? AppTheme.primaryLight : NoirColors.soft, weight: on ? FontWeight.w500 : FontWeight.w400)),
        ]),
      ),
    );
  }
}

class _Badged extends StatelessWidget {
  final bool show;
  final Widget child;
  const _Badged({required this.show, required this.child});

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        child,
        if (show)
          Positioned(
            top: -2,
            right: -4,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppTheme.primaryLight),
            ),
          ),
      ]);
}

/// Riel a la izquierda, contenido en el centro y el tocadiscos a la derecha.
class NoirDesktopShell extends StatefulWidget {
  final SkinShell shell;
  final Widget content;
  const NoirDesktopShell({super.key, required this.shell, required this.content});

  @override
  State<NoirDesktopShell> createState() => _NoirDesktopShellState();
}

class _NoirDesktopShellState extends State<NoirDesktopShell> {
  final _content = GlobalKey();

  @override
  void initState() {
    super.initState();
    // El vinilo es la gracia del tema: en una ventana con sitio empieza a la vista.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && MediaQuery.sizeOf(context).width >= 1100) widget.shell.setPanelOpen(true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final width = MediaQuery.sizeOf(context).width;
    final left = context.select<SettingsProvider, DesktopPanelSide>((s) => s.desktopPanelSide) == DesktopPanelSide.left;
    final panel = SizedBox(
      width: width >= 1500 ? 400 : (width >= 1200 ? 350 : 300),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xB30A0607),
          border: Border(
            left: left ? BorderSide.none : const BorderSide(color: NoirColors.line),
            right: left ? const BorderSide(color: NoirColors.line) : BorderSide.none,
          ),
        ),
        child: NoirDesktopNowPlaying(shell: shell),
      ),
    );
    return Scaffold(
      backgroundColor: NoirColors.ground,
      body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Rail(shell: shell),
        if (shell.panelOpen && left) panel,
        Expanded(
          child: Column(children: [
            Expanded(child: KeyedSubtree(key: _content, child: widget.content)),
            if (!shell.panelOpen) NoirDesktopBar(shell: shell),
          ]),
        ),
        if (shell.panelOpen && !left) panel,
      ]),
    );
  }
}

class _Rail extends StatelessWidget {
  final SkinShell shell;
  const _Rail({required this.shell});

  @override
  Widget build(BuildContext context) {
    final unread = context.select<NotificationsProvider, int>((n) => n.unreadCount);
    Widget page(SkinPage p) => _RailItem(
          key: Key('noir_rail_${p.name}'),
          glyph: _glyph(p),
          label: noirPageName(context, p),
          active: shell.page == p,
          badge: shell.badgeOf(p),
          onTap: () => shell.selectPage(p),
        );
    return DecoratedBox(
      decoration: const BoxDecoration(
          color: Color(0xFF070405), border: Border(right: BorderSide(color: NoirColors.line))),
      child: SizedBox(
        width: MediaQuery.textScalerOf(context).scale(196).clamp(196, 236),
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    GuideTarget(GuideTargetId.navigation,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          for (final p in kNoirPages) page(p),
                        ])),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                      child: Divider(height: 1, color: NoirColors.line),
                    ),
                    page(SkinPage.inbox),
                    page(SkinPage.add),
                    _RailItem(
                        glyph: NoirGlyph.mix,
                        label: NoirStrings.mixer.of(context),
                        onTap: () => shell.push(HeardyMixerScreen.route())),
                    const Spacer(),
                    const SizedBox(height: 10),
                    _RailItem(
                        glyph: NoirGlyph.bell,
                        label: NoirStrings.notifications.of(context),
                        badge: unread,
                        onTap: () => shell.push(MaterialPageRoute(builder: (_) => const NotificationsScreen()))),
                    page(SkinPage.settings),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  final NoirGlyph glyph;
  final String label;
  final bool active;
  final int badge;
  final VoidCallback onTap;
  const _RailItem(
      {super.key, required this.glyph, required this.label, this.active = false, this.badge = 0, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final look = NoirLook.of(context);
    return NoirPress(
      onTap: onTap,
      label: badge > 0 ? '$label, $badge' : label,
      selected: active,
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: active ? AppTheme.primary.withValues(alpha: .13) : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          NoirIcon(glyph,
              size: 21, color: active ? AppTheme.primaryLight : NoirColors.soft, glow: active ? look.glowColor(.6) : null),
          const SizedBox(width: 13),
          Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: noirSans(14, weight: active ? FontWeight.w500 : FontWeight.w400))),
          if (badge > 0) Text('$badge', style: noirSans(12.5, weight: FontWeight.w600, color: AppTheme.primaryLight)),
        ]),
      ),
    );
  }
}

/// Empuja una pantalla dentro del contenido si hay armazón.
void noirPush(BuildContext context, Widget Function() screen) {
  final route = MaterialPageRoute<void>(builder: (_) => screen());
  final shell = SkinShellScope.maybeOf(context);
  shell == null ? Navigator.of(context).push(route) : shell.push(route);
}

/// Lo que en la maqueta era el perfil: Ajustes y las pantallas de uso ocasional.
Future<void> showNoirProfile(BuildContext context) {
  final shell = SkinShellScope.of(context);
  NoirMenuItem item(NoirGlyph g, SkinText label, VoidCallback go, {int badge = 0, Key? key}) =>
      NoirMenuItem(g, label.of(context), go, badge: badge, key: key);
  return showNoirMenu(context, title: 'Heardy', subtitle: NoirStrings.tagline.of(context), items: [
    item(NoirGlyph.settings, NoirStrings.settings, () => shell.selectPage(SkinPage.settings),
        key: const Key('noir_open_settings')),
    item(NoirGlyph.plus, NoirStrings.add, () => shell.selectPage(SkinPage.add), badge: shell.badgeOf(SkinPage.add)),
    item(NoirGlyph.inbox, NoirStrings.inbox, () => shell.selectPage(SkinPage.inbox),
        badge: shell.badgeOf(SkinPage.inbox)),
    item(NoirGlyph.friends, NoirStrings.friends, () => openFriends(context)),
    item(NoirGlyph.clock, NoirStrings.history, () => noirPush(context, () => const HistoryScreen())),
    item(NoirGlyph.spark, NoirStrings.smartLists, () => noirPush(context, () => const SmartListsScreen())),
  ]);
}

/// Ilustración suave detrás del contenido de escritorio.
class NoirBackdrop extends StatelessWidget {
  final Widget child;
  const NoirBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final wide = SkinShellScope.maybeOf(context)?.isDesktop ?? false;
    if (!wide || !NoirLook.of(context).glow) return NoirGround(child: child);
    return NoirGround(
      child: Stack(children: [
        const Positioned.fill(child: ExcludeSemantics(child: NoirArt('fondo', opacity: .55))),
        Positioned.fill(child: child),
      ]),
    );
  }
}
