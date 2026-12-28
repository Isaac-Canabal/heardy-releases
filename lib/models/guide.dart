import '../l10n/app_localizations.dart';
import 'nav_tab.dart';

/// Guías de la app. Los nombres se guardan en preferencias (completadas).
enum GuideId { basic, mixes, more }

/// Lo que una guía puede resaltar. Cada pantalla envuelve su control real con
/// `GuideTarget`.
enum GuideTargetId {
  navigation,
  chooseFolder,
  inboxRescan,
  inboxImport,
  inboxOtherDevices,
  newPlaylist,
  playlistList,
  smartLists,
  friends,
  linkField,
  analyzeLink,
  addLinkToPlaylist,
  exploreSearch,
  searchScope,
  mixerButton,
  mixesEntry,
  mixerSong,
  mixerQuality,
  mixerStart,
  transitionsSwitch,
  transitionsPrepareAll,
  transitionsPair,
  settingsAccount,
  settingsGuides,
  settingsLibrary,
  settingsFolderSync,
  settingsLanSync,
  equalizer,
  lyrics,
  settingsThemes,
  settingsStatistics,
  statistics,

  // Para los controles propios del tema activo. Cada tema les pone nombre en su
  // `<id>_guides.dart`; no chocan porque sólo hay un tema en pantalla.
  skin1,
  skin2,
  skin3,
  skin4,
  skin5,
  skin6,
  skin7,
  skin8,
}

/// Listas largas en las que hay que desplazarse hasta el objetivo.
enum GuideAreaId { settings, mixer, transitions }

/// Pantallas que la guía abre por su cuenta encima de una pestaña.
enum GuidePlace { search, mixer, transitionPlaylist, transitions, nowPlaying, statistics, library }

/// Foto de lo que las condiciones de los pasos necesitan saber.
class GuideFacts {
  final bool hasFolder;
  final int playlistCount;

  /// Hay una playlist local con al menos dos canciones.
  final bool hasTransitionPlaylist;

  /// Heardy Mixer funciona en este dispositivo.
  final bool hasMixer;
  final Set<GuideTargetId> visible;
  final Set<GuideAreaId> visibleAreas;

  const GuideFacts({
    this.hasFolder = false,
    this.playlistCount = 0,
    this.hasTransitionPlaylist = false,
    this.hasMixer = true,
    this.visible = const {},
    this.visibleAreas = const {},
  });
}

typedef GuideCopy = String Function(AppLocalizations l10n, {required bool desktop});

/// Qué le falta a la app para que un paso tenga sentido.
enum GuideRequirement { folder, transitionPlaylist }

class GuideStep {
  final GuideTargetId target;
  final GuideCopy copy;
  final NavTabId? tab;
  final GuidePlace? place;
  final GuideAreaId? area;

  /// El control resaltado se puede usar de verdad a través del hueco.
  final bool interactive;

  /// El resultado aparece junto al control: la tarjeta se aparta.
  final bool keepClear;
  final GuideRequirement? requires;

  /// Avanza sola cuando pasa de falso a verdadero. [entry] es la foto tomada al
  /// entrar en el paso y [seen] si el objetivo llegó a verse.
  final bool Function(GuideFacts now, GuideFacts entry, bool seen)? done;
  final bool Function(GuideFacts facts)? skip;

  const GuideStep({
    required this.target,
    required this.copy,
    this.tab,
    this.place,
    this.area,
    this.interactive = false,
    this.keepClear = false,
    this.requires,
    this.done,
    this.skip,
  });
}
