import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/nav_tab.dart';
import '../skin.dart';
import '../skin_strings.dart';
import 'canto_strings.dart';

GuideCopy _say(SkinText text) => (AppLocalizations l, {required bool desktop}) => text.resolve(l.localeName);

/// El recorrido propio de Canto; detrás van las guías comunes.
final cantoGuide = SkinGuide(
  key: 'canto_tour',
  // Con `mixes` se busca de antemano una playlist que poder abrir.
  base: GuideId.mixes,
  title: (l) => CantoStrings.guideTitle.resolve(l.localeName),
  description: (l) => CantoStrings.guideDescription.resolve(l.localeName),
  steps: [
    GuideStep(target: GuideTargetId.playlistList, tab: NavTabId.home, copy: _say(CantoStrings.guideShelf)),
    GuideStep(target: GuideTargetId.playlistList, tab: NavTabId.home, interactive: true, copy: _say(CantoStrings.guidePull)),
    GuideStep(target: GuideTargetId.skin3, tab: NavTabId.home, copy: _say(CantoStrings.guideToday)),
    GuideStep(target: GuideTargetId.smartLists, tab: NavTabId.home, copy: _say(CantoStrings.guideMore)),
    GuideStep(
      target: GuideTargetId.navigation,
      tab: NavTabId.home,
      copy: (l, {required desktop}) => (desktop ? CantoStrings.guideNavDesktop : CantoStrings.guideNav).resolve(l.localeName),
    ),
    GuideStep(
      target: GuideTargetId.skin4,
      tab: NavTabId.home,
      place: GuidePlace.transitionPlaylist,
      skip: (facts) => !facts.hasTransitionPlaylist,
      interactive: true,
      copy: _say(CantoStrings.guidePlaylist),
    ),
    GuideStep(target: GuideTargetId.lyrics, tab: NavTabId.home, place: GuidePlace.nowPlaying, copy: _say(CantoStrings.guideHand)),
    GuideStep(target: GuideTargetId.linkField, tab: NavTabId.add, copy: _say(CantoStrings.guideGaps)),
    GuideStep(target: GuideTargetId.statistics, tab: NavTabId.home, place: GuidePlace.statistics, copy: _say(CantoStrings.guideStats)),
    GuideStep(target: GuideTargetId.settingsThemes, tab: NavTabId.settings, copy: _say(CantoStrings.guideThemes)),
  ],
);
