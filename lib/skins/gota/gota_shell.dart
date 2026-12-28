import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../widgets/guide_target.dart';
import '../skin_page.dart';
import 'gota_icons.dart';
import 'gota_palette.dart';
import 'gota_player.dart';
import 'gota_strings.dart';
import 'gota_tide.dart';
import 'gota_widgets.dart';

/// Móvil: el contenido y, debajo, tres secciones más la canción actual.
class GotaMobileShell extends StatelessWidget {
  final SkinShell shell;
  final Widget content;
  const GotaMobileShell({super.key, required this.shell, required this.content});

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Material(
      color: tones.paper,
      child: Column(
        children: [
          Expanded(
            // La barra ya respeta el borde inferior.
            child: MediaQuery.removePadding(context: context, removeBottom: true, child: content),
          ),
          GuideTarget(
            GuideTargetId.navigation,
            child: Container(
              decoration: BoxDecoration(
                color: tones.paper,
                border: Border(top: BorderSide(color: tones.line, width: 1.8)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
                  child: Row(
                    children: [
                      _NavItem(shell, SkinPage.home, GotaIcons.home, GotaStrings.home.of(context)),
                      _NavItem(shell, SkinPage.add, GotaIcons.add, GotaStrings.add.of(context)),
                      _NavItem(shell, SkinPage.statistics, GotaIcons.bars, l10n.statsScreenTitle),
                      const SizedBox(width: 8),
                      const _NowCircle(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem(this.shell, this.page, this.icon, this.label);
  final SkinShell shell;
  final SkinPage page;
  final GotaIcons icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final current = shell.page == page;
    final badge = page == SkinPage.home ? 0 : shell.badgeOf(page);
    return Expanded(
      child: GotaTap(
        onTap: () => shell.selectPage(page),
        selected: current,
        label: badge > 0 ? '$label, $badge' : label,
        radius: 18,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Badge(
                isLabelVisible: badge > 0,
                label: Text(badge > 99 ? '99+' : '$badge', textScaler: TextScaler.noScaling),
                backgroundColor: tones.accent,
                textColor: tones.onAccent,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: kGotaEase,
                  width: 52,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(
                    color: current ? tones.ink : tones.ink.withValues(alpha: 0),
                    shape: const StadiumBorder(),
                  ),
                  child: GotaIcon(icon, color: current ? Colors.white : tones.text),
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    maxLines: 1,
                    style: current ? GotaType.heading(12.5, tones.text) : GotaType.text(12.5, tones.text)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NowCircle extends StatefulWidget {
  const _NowCircle();

  @override
  State<_NowCircle> createState() => _NowCircleState();
}

class _NowCircleState extends State<_NowCircle> with SingleTickerProviderStateMixin, GotaTideState {
  @override
  Widget build(BuildContext context) => GotaNowPlaying(builder: (context, item) {
        final tones = GotaTones.of(context);
        if (item == null) {
          return ExcludeSemantics(
            child: GotaRing(
              value: 0,
              size: 60,
              child: GotaIcon(GotaIcons.drop, color: tones.line, size: 28),
            ),
          );
        }
        return GotaTap(
          key: const Key('gota_now_circle'),
          onTap: () => openGotaPlayer(context),
          radius: 30,
          label: '${GotaStrings.openPlayer.of(context)}: ${item.title}',
          child: GotaProgressCover(tide: tide, item: item, size: 60),
        );
      });
}
