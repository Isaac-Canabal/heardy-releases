import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/music_provider.dart';
import '../../services/desktop_mini_mode_service.dart';
import '../../widgets/guide_target.dart';
import '../skin_page.dart';
import 'bastidor_strings.dart';
import 'folders_page.dart';
import 'rack_kit.dart';
import 'rack_layout.dart';
import 'rack_look.dart';
import 'rack_now.dart';
import 'rack_panel.dart';
import 'rack_selector.dart';

/// Móvil: la pantalla, lo que suena y el mando.
class MobileRack extends StatelessWidget {
  final SkinShell shell;
  final Widget content;
  const MobileRack({super.key, required this.shell, required this.content});

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final onPanel = shell.page == SkinPage.nowPlaying;
    return Scaffold(
      backgroundColor: p.chassis,
      body: Column(children: [
        Expanded(child: content),
        // Fuera del panel; en él ya se ve lo que suena.
        if (!onPanel) const RackMiniBar(),
        // Al montar el panel, su bandeja ocupa el sitio del mando.
        ValueListenableBuilder<bool>(
          valueListenable: rackEditing,
          builder: (context, editing, _) => editing && onPanel
              ? ColoredBox(
                  color: p.well,
                  child: SizedBox(width: double.infinity, height: MediaQuery.paddingOf(context).bottom))
              : SafeArea(
                  top: false,
                  child: GuideTarget(
                    GuideTargetId.navigation,
                    child: PageSelector(page: shell.page, onSelected: shell.selectPage, badgeOf: shell.badgeOf),
                  ),
                ),
        ),
      ]),
    );
  }
}

/// Medidas del bastidor ancho: columna de carpetas, contenido y panel.
({double rail, double panel}) desktopSplit(double width) => (
      rail: (width * .18).clamp(188.0, 260.0),
      panel: (width * .41).clamp(420.0, 680.0),
    );

/// Escritorio: todo atornillado al mismo bastidor.
class DesktopRack extends StatelessWidget {
  final SkinShell shell;
  final Widget content;
  const DesktopRack({super.key, required this.shell, required this.content});

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final p = look.paint;
    return Material(
      color: p.wall,
      child: LayoutBuilder(builder: (context, box) {
        final split = desktopSplit(box.maxWidth);
        Widget bay(Widget child) => ClipRRect(
            borderRadius: BorderRadius.circular(look.radius), child: ColoredBox(color: p.chassis, child: child));
        return Padding(
          padding: const EdgeInsets.all(8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(width: split.rail, child: bay(_Rail(shell: shell))),
            const SizedBox(width: 8),
            Expanded(child: bay(content)),
            const SizedBox(width: 8),
            if (shell.panelOpen)
              SizedBox(
                width: split.panel,
                child: bay(RackPanelView(
                  columns: kDesktopColumns,
                  actions: [
                    RackKey(
                      icon: Icons.picture_in_picture_alt_sharp,
                      tooltip: AppLocalizations.of(context)!.desktopMiniModeEnter,
                      height: 44,
                      padding: EdgeInsets.zero,
                      onPressed: () => DesktopMiniModeService.instance.enter(),
                    ),
                    RackKey(
                      key: const Key('bastidor_hide_panel'),
                      icon: Icons.last_page_sharp,
                      tooltip: AppLocalizations.of(context)!.desktopHideNowPlaying,
                      height: 44,
                      padding: EdgeInsets.zero,
                      onPressed: () => shell.setPanelOpen(false),
                    ),
                  ],
                )),
              )
            else
              SizedBox(width: 64, child: bay(_ClosedPanel(shell: shell))),
          ]),
        );
      }),
    );
  }
}

/// El panel recogido: sigue habiendo qué suena, reproducir y saltar.
class _ClosedPanel extends StatelessWidget {
  final SkinShell shell;
  const _ClosedPanel({required this.shell});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(8),
        child: NowBuilder(
          builder: (context, handler, item) => Column(children: [
            RackKey(
              key: const Key('bastidor_show_panel'),
              icon: Icons.first_page_sharp,
              tooltip: AppLocalizations.of(context)!.desktopShowNowPlaying,
              padding: EdgeInsets.zero,
              onPressed: () => shell.setPanelOpen(true),
            ),
            const Spacer(),
            if (item != null) ...[
              ItemCover(item: item, size: 48),
              const SizedBox(height: 8),
              const PlayKey(padding: EdgeInsets.zero),
              const SizedBox(height: 6),
              RackKey(
                icon: Icons.skip_next_sharp,
                tooltip: BastidorStrings.next.of(context),
                padding: EdgeInsets.zero,
                onPressed: handler.skipToNext,
              ),
            ],
          ]),
        ),
      );
}

class _Rail extends StatelessWidget {
  final SkinShell shell;
  const _Rail({required this.shell});

  static const _pages = [
    (SkinPage.home, Icons.home_sharp),
    (SkinPage.add, Icons.add_link_sharp),
    (SkinPage.explore, Icons.radio_sharp),
    (SkinPage.inbox, Icons.inbox_sharp),
    (SkinPage.nowPlaying, Icons.lyrics_sharp),
    (SkinPage.settings, Icons.settings_sharp),
  ];

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    String name(SkinPage page) => switch (page) {
          SkinPage.home => BastidorStrings.home.of(context),
          SkinPage.add => BastidorStrings.add.of(context),
          SkinPage.explore => l10n.exploreTitle,
          SkinPage.inbox => BastidorStrings.inbox.of(context),
          SkinPage.nowPlaying => BastidorStrings.nowPage.of(context),
          _ => BastidorStrings.settings.of(context),
        };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(look.margin, look.margin, look.margin, 4),
        child: GuideTarget(
          GuideTargetId.navigation,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (page, icon) in _pages)
              _RailItem(
                key: Key('bastidor_nav_${page.name}'),
                icon: icon,
                label: name(page),
                badge: page == SkinPage.home ? 0 : shell.badgeOf(page),
                selected: page == shell.page,
                onTap: () => shell.selectPage(page),
              ),
          ]),
        ),
      ),
      Divider(height: 13, thickness: 1, color: look.paint.line),
      // La carpeta abierta vive en el navegador interno; se marca la última que
      // cargó la biblioteca.
      Expanded(
        child: FoldersPage(rail: true, openId: context.select<MusicProvider, String?>((m) => m.currentPlaylistId)),
      ),
    ]);
  }
}

class _RailItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final int badge;
  final bool selected;
  final VoidCallback onTap;
  const _RailItem(
      {super.key,
      required this.icon,
      required this.label,
      required this.badge,
      required this.selected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final ink = selected ? p.plate : p.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? p.ink : Colors.transparent,
        borderRadius: BorderRadius.circular(3),
        child: InkWell(
          borderRadius: BorderRadius.circular(3),
          hoverColor: p.ink.withValues(alpha: .1),
          focusColor: p.ink.withValues(alpha: .18),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(children: [
                Icon(icon, size: 21, color: ink),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(label,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.row(ink, size: 17)),
                ),
                if (badge > 0)
                  Text('$badge', style: RackType.digits(selected ? p.plate : p.accentText, size: 14)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
