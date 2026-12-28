import '../../models/guide.dart';
import '../../models/nav_tab.dart';
import '../skin.dart';
import 'gota_strings.dart';

/// Los controles propios de Gota que la guía señala.
abstract final class GotaGuideTargets {
  static const now = GuideTargetId.skin1;
  static const shortcuts = GuideTargetId.skin2;
  static const customize = GuideTargetId.skin3;
  static const tide = GuideTargetId.skin4;
  static const precise = GuideTargetId.skin5;
}

final gotaGuide = SkinGuide(
  key: 'gota_tour',
  title: (l) => GotaStrings.guideTitle.resolve(l.localeName),
  description: (l) => GotaStrings.guideDescription.resolve(l.localeName),
  steps: [
    GuideStep(target: GotaGuideTargets.now, tab: NavTabId.home, copy: (l, {required desktop}) =>
          (desktop ? GotaStrings.guideNowDesktop : GotaStrings.guideNow).resolve(l.localeName)),
    GuideStep(
      target: GuideTargetId.navigation,
      tab: NavTabId.home,
      copy: (l, {required desktop}) =>
          (desktop ? GotaStrings.guideNavigationDesktop : GotaStrings.guideNavigation).resolve(l.localeName),
    ),
    GuideStep(
      target: GuideTargetId.playlistList,
      tab: NavTabId.home,
      copy: (l, {required desktop}) =>
          (desktop ? GotaStrings.guidePlaylistsDesktop : GotaStrings.guidePlaylists).resolve(l.localeName),
    ),
    GuideStep(target: GotaGuideTargets.shortcuts, tab: NavTabId.home, copy: GotaStrings.guideShortcuts.guide),
    GuideStep(target: GotaGuideTargets.customize, tab: NavTabId.home, copy: GotaStrings.guideCustomize.guide),
    GuideStep(target: GotaGuideTargets.tide, place: GuidePlace.nowPlaying, copy: GotaStrings.guideInk.guide),
    GuideStep(target: GotaGuideTargets.precise, place: GuidePlace.nowPlaying, copy: GotaStrings.guidePrecise.guide),
    GuideStep(target: GuideTargetId.linkField, tab: NavTabId.add, copy: GotaStrings.guideAdd.guide),
    GuideStep(target: GuideTargetId.statistics, place: GuidePlace.statistics, copy: GotaStrings.guideStats.guide),
  ],
);
