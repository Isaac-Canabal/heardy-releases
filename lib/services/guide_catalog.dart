import '../l10n/app_localizations.dart';
import '../models/guide.dart';
import '../models/nav_tab.dart';

String guideTitle(AppLocalizations l10n, GuideId id) => switch (id) {
      GuideId.basic => l10n.guideBasicTitle,
      GuideId.mixes => l10n.guideMixesTitle,
      GuideId.more => l10n.guideMoreTitle,
    };

String guideDescription(AppLocalizations l10n, GuideId id) => switch (id) {
      GuideId.basic => l10n.guideBasicBody,
      GuideId.mixes => l10n.guideMixesBody,
      GuideId.more => l10n.guideMoreBody,
    };

List<GuideStep> guideSteps(GuideId id) => switch (id) {
      GuideId.basic => _basic,
      GuideId.mixes => _mixes,
      GuideId.more => _more,
    };

bool _noFolder(GuideFacts f) => !f.hasFolder;
bool _noMixer(GuideFacts f) => !f.hasMixer;
bool _noTransitions(GuideFacts f) => !f.hasTransitionPlaylist;

final List<GuideStep> _basic = [
  GuideStep(
    target: GuideTargetId.navigation,
    tab: NavTabId.home,
    copy: (l, {required desktop}) => l.guideStepNavigation,
  ),
  GuideStep(
    target: GuideTargetId.chooseFolder,
    tab: NavTabId.inbox,
    interactive: true,
    copy: (l, {required desktop}) => desktop ? l.guideStepFolderDesktop : l.guideStepFolder,
    done: (now, entry, seen) => now.hasFolder,
    skip: (f) => f.hasFolder,
  ),
  GuideStep(
    target: GuideTargetId.inboxRescan,
    tab: NavTabId.inbox,
    copy: (l, {required desktop}) => l.guideStepRescan,
  ),
  GuideStep(
    target: GuideTargetId.newPlaylist,
    tab: NavTabId.home,
    interactive: true,
    copy: (l, {required desktop}) => l.guideStepNewPlaylist,
    done: (now, entry, seen) => now.playlistCount > entry.playlistCount,
  ),
  GuideStep(
    target: GuideTargetId.playlistList,
    tab: NavTabId.home,
    copy: (l, {required desktop}) => l.guideStepPlaylistFolder,
  ),
  GuideStep(
    target: GuideTargetId.linkField,
    tab: NavTabId.add,
    interactive: true,
    keepClear: true,
    requires: GuideRequirement.folder,
    copy: (l, {required desktop}) => l.guideStepPasteLink,
    done: (now, entry, seen) => now.visible.contains(GuideTargetId.addLinkToPlaylist),
  ),
  GuideStep(
    target: GuideTargetId.analyzeLink,
    tab: NavTabId.add,
    interactive: true,
    keepClear: true,
    requires: GuideRequirement.folder,
    copy: (l, {required desktop}) => l.guideStepAnalyze,
    done: (now, entry, seen) => now.visible.contains(GuideTargetId.addLinkToPlaylist),
    skip: (f) => _noFolder(f) || f.visible.contains(GuideTargetId.addLinkToPlaylist),
  ),
  GuideStep(
    target: GuideTargetId.addLinkToPlaylist,
    tab: NavTabId.add,
    interactive: true,
    requires: GuideRequirement.folder,
    copy: (l, {required desktop}) => l.guideStepAddToPlaylist,
    // Tras añadirla, la app limpia el análisis y el botón desaparece.
    done: (now, entry, seen) => seen && !now.visible.contains(GuideTargetId.addLinkToPlaylist),
    skip: _noFolder,
  ),
  GuideStep(
    target: GuideTargetId.exploreSearch,
    tab: NavTabId.explore,
    interactive: true,
    copy: (l, {required desktop}) => l.guideStepExploreSearch,
    done: (now, entry, seen) => now.visible.contains(GuideTargetId.searchScope),
  ),
  GuideStep(
    target: GuideTargetId.searchScope,
    tab: NavTabId.explore,
    place: GuidePlace.search,
    copy: (l, {required desktop}) => l.guideStepSearchScope,
  ),
  GuideStep(
    target: GuideTargetId.settingsAccount,
    tab: NavTabId.settings,
    area: GuideAreaId.settings,
    copy: (l, {required desktop}) => l.guideStepAccount,
  ),
  GuideStep(
    target: GuideTargetId.settingsLibrary,
    tab: NavTabId.settings,
    area: GuideAreaId.settings,
    copy: (l, {required desktop}) => l.guideStepLibrarySettings,
  ),
  GuideStep(
    target: GuideTargetId.settingsGuides,
    tab: NavTabId.settings,
    area: GuideAreaId.settings,
    copy: (l, {required desktop}) => l.guideStepReplay,
  ),
];

final List<GuideStep> _mixes = [
  GuideStep(
    target: GuideTargetId.mixerButton,
    tab: NavTabId.explore,
    interactive: true,
    copy: (l, {required desktop}) => l.guideStepMixer,
    skip: _noMixer,
    done: (now, entry, seen) => now.visibleAreas.contains(GuideAreaId.mixer),
  ),
  GuideStep(
    target: GuideTargetId.mixerSong,
    tab: NavTabId.explore,
    place: GuidePlace.mixer,
    area: GuideAreaId.mixer,
    copy: (l, {required desktop}) => l.guideStepMixerSongs,
    skip: _noMixer,
  ),
  GuideStep(
    target: GuideTargetId.mixerQuality,
    tab: NavTabId.explore,
    place: GuidePlace.mixer,
    area: GuideAreaId.mixer,
    copy: (l, {required desktop}) => l.guideStepMixerQuality,
    skip: _noMixer,
  ),
  GuideStep(
    target: GuideTargetId.mixerStart,
    tab: NavTabId.explore,
    place: GuidePlace.mixer,
    area: GuideAreaId.mixer,
    copy: (l, {required desktop}) => l.guideStepMixerStart,
    skip: _noMixer,
  ),
  GuideStep(
    target: GuideTargetId.mixesEntry,
    tab: NavTabId.explore,
    copy: (l, {required desktop}) => l.guideStepMixes,
  ),
  GuideStep(
    target: GuideTargetId.transitionsSwitch,
    tab: NavTabId.home,
    place: GuidePlace.transitionPlaylist,
    interactive: true,
    requires: GuideRequirement.transitionPlaylist,
    copy: (l, {required desktop}) => l.guideStepTransitions,
  ),
  GuideStep(
    target: GuideTargetId.transitionsPrepareAll,
    tab: NavTabId.home,
    place: GuidePlace.transitions,
    area: GuideAreaId.transitions,
    copy: (l, {required desktop}) => l.guideStepTransitionsPrepare,
    skip: _noTransitions,
  ),
  GuideStep(
    target: GuideTargetId.transitionsPair,
    tab: NavTabId.home,
    place: GuidePlace.transitions,
    area: GuideAreaId.transitions,
    copy: (l, {required desktop}) => l.guideStepTransitionsPair,
    skip: _noTransitions,
  ),
];

final List<GuideStep> _more = [
  GuideStep(
    target: GuideTargetId.smartLists,
    tab: NavTabId.home,
    copy: (l, {required desktop}) => l.guideStepSmartLists,
  ),
  GuideStep(
    target: GuideTargetId.friends,
    tab: NavTabId.home,
    copy: (l, {required desktop}) => l.guideStepFriends,
  ),
  GuideStep(
    target: GuideTargetId.inboxImport,
    tab: NavTabId.inbox,
    copy: (l, {required desktop}) => l.guideStepImport,
  ),
  GuideStep(
    target: GuideTargetId.inboxOtherDevices,
    tab: NavTabId.inbox,
    copy: (l, {required desktop}) => l.guideStepOtherDevices,
  ),
  GuideStep(
    target: GuideTargetId.settingsFolderSync,
    tab: NavTabId.settings,
    area: GuideAreaId.settings,
    copy: (l, {required desktop}) => l.guideStepFolderSync,
  ),
  GuideStep(
    target: GuideTargetId.settingsLanSync,
    tab: NavTabId.settings,
    area: GuideAreaId.settings,
    copy: (l, {required desktop}) => l.guideStepLanSync,
  ),
  GuideStep(
    target: GuideTargetId.equalizer,
    tab: NavTabId.settings,
    area: GuideAreaId.settings,
    copy: (l, {required desktop}) => l.guideStepEqualizer,
  ),
  GuideStep(
    target: GuideTargetId.lyrics,
    tab: NavTabId.home,
    place: GuidePlace.nowPlaying,
    copy: (l, {required desktop}) => l.guideStepLyrics,
  ),
];
