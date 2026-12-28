import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../screens/heardy_mixer_screen.dart';
import '../../screens/logic/explore_flow_mixin.dart';
import '../../screens/mixes_screen.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/remote_track_actions_mixin.dart';
import 'sumi_look.dart';
import 'sumi_parts.dart';
import 'sumi_print.dart';

class SumiExplore extends StatefulWidget {
  final bool active;
  const SumiExplore({super.key, this.active = true});
  @override
  State<SumiExplore> createState() => _SumiExploreState();
}

class _SumiExploreState extends State<SumiExplore>
    with RemoteTrackActionsMixin<SumiExplore>, WidgetsBindingObserver, ExploreFlowMixin<SumiExplore> {
  @override
  bool get exploreActive => widget.active;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final paper = SumiLook.of(context).paper;
    final explore = watchExplore();
    return SafeArea(
      bottom: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SumiHead(l10n.exploreTitle, actions: [
          GuideTarget(
            GuideTargetId.mixerButton,
            child: SumiTool(SumiGlyph.mezcla,
                key: const Key('explore_mixer_button'),
                label: l10n.mixerTitle,
                color: paper.text,
                onTap: () => Navigator.of(context).push(HeardyMixerScreen.route())),
          ),
          SumiTool(SumiGlyph.ajustes,
              key: const Key('explore_customize_button'),
              label: l10n.exploreCustomizeTooltip,
              color: paper.text,
              onTap: openCustomize),
          Tooltip(
            message: l10n.exploreRefreshTooltip,
            child: SumiTap(
              key: const Key('explore_refresh_button'),
              onTap: refreshExplore,
              child: SizedBox.square(dimension: 48, child: Icon(Icons.refresh_rounded, color: paper.text, size: 26)),
            ),
          ),
        ]),
        Expanded(
          child: RefreshIndicator(
            onRefresh: refreshExplore,
            color: paper.text,
            backgroundColor: paper.paper,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: GuideTarget(
                    GuideTargetId.exploreSearch,
                    child: SumiTap(
                      key: const Key('explore_search_field'),
                      sink: false,
                      onTap: openExploreSearch,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 54),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: paper.text, width: 2))),
                        child: Row(children: [
                          SumiIcon(SumiGlyph.lupa, size: 22, color: paper.text),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(l10n.exploreSearchHint,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: sumiText(20, paper.text2)),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
                  child: GuideTarget(
                    GuideTargetId.mixesEntry,
                    child: SumiLine(l10n.mixesTitle,
                        key: const Key('explore_mixes_entry'),
                        note: l10n.mixesEntrySubtitle,
                        glyph: SumiGlyph.cola,
                        trailing: SumiIcon(SumiGlyph.adelante, size: 18, color: paper.text2),
                        onTap: () => Navigator.of(context).push(MixesScreen.route())),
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
      ]),
    );
  }
}
