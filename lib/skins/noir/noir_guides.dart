import '../../models/guide.dart';
import '../../models/nav_tab.dart';
import '../skin.dart';
import 'noir_strings.dart';

/// Controles propios de Noir que señala su guía.
abstract final class NoirTargets {
  static const search = GuideTargetId.skin1;
  static const profile = GuideTargetId.skin2;
  static const tabs = GuideTargetId.skin3;
  static const add = GuideTargetId.skin4;
  static const record = GuideTargetId.skin6;
  static const chart = GuideTargetId.skin7;
}

final noirTour = SkinGuide(
  key: 'noir_tour',
  title: (l) => NoirStrings.tour.resolve(l.localeName),
  description: (l) => NoirStrings.tourBody.resolve(l.localeName),
  steps: [
    GuideStep(target: GuideTargetId.navigation, tab: NavTabId.home, copy: NoirStrings.gNav.guide),
    GuideStep(target: NoirTargets.search, tab: NavTabId.home, copy: NoirStrings.gSearch.guide),
    GuideStep(target: NoirTargets.profile, tab: NavTabId.home, copy: NoirStrings.gProfile.guide),
    GuideStep(target: NoirTargets.tabs, place: GuidePlace.library, copy: NoirStrings.gTabs.guide),
    GuideStep(target: NoirTargets.add, place: GuidePlace.library, copy: NoirStrings.gAdd.guide),
    GuideStep(target: NoirTargets.record, place: GuidePlace.nowPlaying, copy: NoirStrings.gDisc.guide),
    GuideStep(target: NoirTargets.chart, place: GuidePlace.statistics, copy: NoirStrings.gStats.guide),
    GuideStep(
        target: GuideTargetId.settingsThemes,
        tab: NavTabId.settings,
        area: GuideAreaId.settings,
        copy: NoirStrings.gThemes.guide),
  ],
);

/// Las guías de siempre, con las playlists donde Noir las tiene: en Biblioteca.
SkinGuide noirRelocated(SkinGuide guide) => SkinGuide(
      key: guide.key,
      base: guide.base,
      title: guide.title,
      description: guide.description,
      steps: [
        for (final s in guide.steps)
          if (s.target == GuideTargetId.newPlaylist || s.target == GuideTargetId.playlistList)
            GuideStep(
              target: s.target,
              copy: s.copy,
              place: GuidePlace.library,
              area: s.area,
              interactive: s.interactive,
              keepClear: s.keepClear,
              requires: s.requires,
              done: s.done,
              skip: s.skip,
            )
          else
            s,
      ],
    );
