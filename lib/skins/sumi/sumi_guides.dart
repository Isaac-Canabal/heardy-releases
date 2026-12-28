import '../../models/guide.dart';
import '../../models/nav_tab.dart';
import '../skin.dart';
import 'sumi_strings.dart';

/// Controles propios del tema que la guía señala.
abstract final class SumiTargets {
  static const index = GuideTargetId.skin1;
  static const hero = GuideTargetId.skin2;
  static const sun = GuideTargetId.skin3;
  static const playerActions = GuideTargetId.skin4;
  static const chart = GuideTargetId.skin5;
  static const dial = GuideTargetId.skin6;
}

final sumiGuide = SkinGuide(
  key: 'sumi',
  title: (l) => SumiStrings.guideTitle.resolve(l.localeName),
  description: (l) => SumiStrings.guideDescription.resolve(l.localeName),
  steps: [
    GuideStep(
      target: GuideTargetId.navigation,
      tab: NavTabId.home,
      copy: (l, {required desktop}) =>
          (desktop ? SumiStrings.guideNavDesktop : SumiStrings.guideNav).resolve(l.localeName),
    ),
    GuideStep(target: SumiTargets.hero, tab: NavTabId.home, copy: SumiStrings.guideHero.guide),
    GuideStep(target: GuideTargetId.playlistList, tab: NavTabId.home, copy: SumiStrings.guideLists.guide),
    GuideStep(target: SumiTargets.index, tab: NavTabId.home, copy: SumiStrings.guideIndex.guide),
    GuideStep(target: SumiTargets.sun, place: GuidePlace.nowPlaying, copy: SumiStrings.guideSun.guide),
    GuideStep(target: SumiTargets.playerActions, place: GuidePlace.nowPlaying, copy: SumiStrings.guideActions.guide),
    GuideStep(target: SumiTargets.chart, place: GuidePlace.statistics, copy: SumiStrings.guideStats.guide),
    GuideStep(target: SumiTargets.dial, place: GuidePlace.statistics, copy: SumiStrings.guideDial.guide),
    GuideStep(target: GuideTargetId.settingsThemes, tab: NavTabId.settings, copy: SumiStrings.guideLook.guide),
  ],
);
