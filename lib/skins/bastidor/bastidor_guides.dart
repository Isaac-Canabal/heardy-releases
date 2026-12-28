import '../../models/guide.dart';
import '../../models/nav_tab.dart';
import '../skin.dart';
import 'bastidor_strings.dart';

/// El mando, las carpetas y el panel. Los controles propios que señala:
/// `skin2` las teclas de arriba, `skin3` los cuatro paneles, `skin4` la rejilla
/// y `skin5` la herramienta de montaje.
final bastidorGuide = SkinGuide(
  key: 'bastidor',
  title: (l) => BastidorStrings.guideTitle.resolve(l.localeName),
  description: (l) => BastidorStrings.guideBody.resolve(l.localeName),
  steps: [
    GuideStep(
      target: GuideTargetId.navigation,
      tab: NavTabId.home,
      copy: (l, {required desktop}) =>
          (desktop ? BastidorStrings.guideRail : BastidorStrings.guideKnob).resolve(l.localeName),
    ),
    GuideStep(
        target: GuideTargetId.playlistList, tab: NavTabId.home, copy: BastidorStrings.guideFolders.guide),
    GuideStep(target: GuideTargetId.skin2, tab: NavTabId.home, copy: BastidorStrings.guideShortcuts.guide),
    GuideStep(
        target: GuideTargetId.skin4, place: GuidePlace.nowPlaying, copy: BastidorStrings.guidePanel.guide),
    GuideStep(
        target: GuideTargetId.skin3, place: GuidePlace.nowPlaying, copy: BastidorStrings.guideBanks.guide),
    GuideStep(target: GuideTargetId.skin5, place: GuidePlace.nowPlaying, copy: BastidorStrings.guideEdit.guide),
    GuideStep(
        target: GuideTargetId.settingsThemes, tab: NavTabId.settings, copy: BastidorStrings.guideOptions.guide),
  ],
);
