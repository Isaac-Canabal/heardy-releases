import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../screens/heardy_mixer_screen.dart';
import '../../screens/logic/explore_flow_mixin.dart';
import '../../screens/mixes_screen.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/remote_track_actions_mixin.dart';
import '../skin_page.dart';
import 'gota_icons.dart';
import 'gota_palette.dart';
import 'gota_widgets.dart';

/// Explorar: las estanterías compartidas bajo la cabecera de Gota.
class GotaExplore extends StatefulWidget {
  final bool active;
  const GotaExplore({super.key, required this.active});

  @override
  State<GotaExplore> createState() => _GotaExploreState();
}

class _GotaExploreState extends State<GotaExplore>
    with RemoteTrackActionsMixin<GotaExplore>, WidgetsBindingObserver, ExploreFlowMixin<GotaExplore> {
  @override
  bool get exploreActive => widget.active;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    final explore = watchExplore();
    final shell = SkinShellScope.maybeOf(context);
    return GotaStatusBar(
      onDark: false,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: tones.mark,
          onRefresh: refreshExplore,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              GotaPageHeader(
                title: l10n.exploreTitle,
                onBack: shell == null || shell.isDesktop ? null : () => shell.selectPage(SkinPage.home),
                actions: [
                  GotaRound(GotaIcons.settings,
                      key: const Key('explore_customize_button'),
                      label: l10n.exploreCustomizeTooltip,
                      onTap: openCustomize),
                  GotaRound(GotaIcons.refresh,
                      key: const Key('explore_refresh_button'),
                      label: l10n.exploreRefreshTooltip,
                      onTap: refreshExplore),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GuideTarget(
                  GuideTargetId.exploreSearch,
                  child: GotaTap(
                    key: const Key('explore_search_field'),
                    onTap: openExploreSearch,
                    radius: 29,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 58),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(29),
                        border: Border.all(color: tones.text, width: 1.8),
                      ),
                      child: Row(
                        children: [
                          GotaIcon(GotaIcons.search, color: tones.text),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(l10n.exploreSearchHint,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GotaType.text(17, tones.muted)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    GuideTarget(
                      GuideTargetId.mixerButton,
                      child: GotaPill(l10n.mixerTitle,
                          key: const Key('explore_mixer_button'),
                          icon: GotaIcons.mix,
                          onTap: () => Navigator.of(context).push(HeardyMixerScreen.route())),
                    ),
                    GuideTarget(
                      GuideTargetId.mixesEntry,
                      child: GotaPill(l10n.mixesTitle,
                          key: const Key('explore_mixes_entry'),
                          icon: GotaIcons.queue,
                          onTap: () => Navigator.of(context).push(MixesScreen.route())),
                    ),
                  ],
                ),
              ),
              if (explore.allHidden)
                buildAllHidden(l10n)
              else
                for (final id in explore.shelves) ?buildShelf(id, explore.gate),
            ],
          ),
        ),
      ),
    );
  }
}
