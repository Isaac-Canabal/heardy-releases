import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/download_provider.dart';
import '../providers/guide_controller.dart';
import '../providers/heardy_mixer_provider.dart';
import '../providers/music_provider.dart';
import '../providers/notifications_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/skin_provider.dart';
import '../providers/update_gate_provider.dart';
import '../services/account_prompt.dart';
import '../services/audio_player_handler.dart';
import '../services/database_helper.dart';
import '../services/desktop_layout.dart';
import '../services/desktop_mini_mode_service.dart';
import '../services/desktop_tray_service.dart';
import '../services/guide_logic.dart';
import '../services/playlist_filter_logic.dart';
import '../widgets/desktop_mini_player_view.dart';
import '../skins/original/original_skin.dart';
import '../skins/skin.dart';
import '../skins/skin_page.dart';
import '../skins/skin_slot.dart';
import '../theme/app_theme.dart';
import '../theme/area_colors.dart';
import '../widgets/desktop_now_playing_panel.dart';
import '../widgets/desktop_playback_bar.dart';
import '../widgets/desktop_shell_scope.dart';
import '../widgets/guide_prompt.dart';
import '../widgets/guide_target.dart';
import '../widgets/max_width_center.dart';
import '../widgets/mini_player.dart';
import '../widgets/server_capacity_gate.dart';
import '../l10n/app_localizations.dart';
import '../models/guide.dart';
import '../models/nav_tab.dart';
import '../models/playlist.dart';
import '../models/now_playing_layout.dart';
import '../theme/nav_tabs.dart';
import 'auth/login_screen.dart';
import 'home_screen.dart';
import 'import_screen.dart';
import 'inbox_screen.dart';
import 'playlist_page.dart';
import 'explore_screen.dart';
import 'heardy_mixer_screen.dart';
import 'now_playing_route.dart';
import 'now_playing_screen.dart';
import 'playlist_transitions_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';
import 'statistics_screen.dart';
import '../theme/app_colors.dart';
import '../widgets/skin_guide_prompt.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen>
    with WidgetsBindingObserver
    implements GuideHost, SkinShell {
  // Un `ValueNotifier` y no un `int` en `setState`: en el escritorio las
  // pestañas viven dentro de la ruta raíz de un `Navigator` anidado, y una
  // ruta ya construida no se reconstruye porque el shell haga `setState`.
  late final ValueNotifier<SkinPage> _tab;
  final GlobalKey<NavigatorState> _contentNav = GlobalKey<NavigatorState>();
  // Al pasar del armazón de un tema al de otro, las secciones se mudan enteras.
  final GlobalKey _pagesKey = GlobalKey();
  bool _panelOpen = false;
  bool _lyricsExpanded = false;
  bool _cinemaMode = false;
  late final GuideController _guides;
  Timer? _guidePromptRetry;
  bool _guideOpenedPanel = false;
  bool _offeringGuide = false;

  @override
  void initState() {
    super.initState();
    _guides = context.read<GuideController>()..attachHost(this);
    // `LegalGate` no deja construir el shell hasta que cargan las preferencias.
    _tab = ValueNotifier<SkinPage>(_initialPage());
    WidgetsBinding.instance.addObserver(this);
    // `MainShellScreen` es el único sitio del árbol con un BuildContext real
    // bajo MaterialApp que se construye una sola vez por proceso (main.dart
    // corre fuera del árbol, sin BuildContext ni navigatorKey) — ver
    // CLAUDE.md, Etapa 16 / B2.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _runFirstPrompts(),
    );
    if (Platform.isWindows) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _initTray());
    }
  }

  Future<void> _initTray() async {
    final l10n = AppLocalizations.of(context)!;
    await DesktopTrayService.instance.init(
      showLabel: l10n.desktopTrayShow,
      quitLabel: l10n.desktopTrayQuit,
    );
  }

  /// Nunca dos preguntas seguidas: la de la cuenta espera al siguiente arranque
  /// si en este se ofreció la guía.
  Future<void> _runFirstPrompts() async {
    final settings = context.read<SettingsProvider>();
    await settings.ensureLoaded();
    if (!mounted) return;
    if (settings.guidePromptAnswered) return _maybeShowAccountPrompt();

    final show = shouldShowGuidePrompt(
      loaded: settings.isLoaded,
      answered: settings.guidePromptAnswered,
      shellVisible: !context.read<UpdateGateProvider>().blocked &&
          (ModalRoute.of(context)?.isCurrent ?? false) &&
          !hasModal,
    );
    if (!show) {
      _guidePromptRetry = Timer(const Duration(seconds: 3), () {
        if (mounted) unawaited(_runFirstPrompts());
      });
      return;
    }
    final wantsGuide = await showGuidePrompt(context);
    if (!mounted) return;
    await settings.markGuidePromptAnswered();
    if (wantsGuide && mounted) await _guides.start(GuideId.basic);
  }

  @override
  bool get hasFolder => context.read<MusicProvider>().libraryRootUri != null;

  @override
  int get playlistCount => context.read<MusicProvider>().playlists.length;

  @override
  NavTabId get currentTab => page.tab ?? NavTabId.home;

  @override
  bool get hasModal =>
      DesktopMiniModeService.instance.isMini.value ||
      _topRouteIsPopup(Navigator.of(context, rootNavigator: true)) ||
      _topRouteIsPopup(_contentNav.currentState);

  static bool _topRouteIsPopup(NavigatorState? navigator) {
    var popup = false;
    // Con un predicado que siempre acepta, `popUntil` sólo mira la ruta de arriba.
    navigator?.popUntil((route) {
      popup = route is PopupRoute;
      return true;
    });
    return popup;
  }

  @override
  Future<String?> findTransitionPlaylist() async {
    final playlists = context.read<MusicProvider>().playlists;
    for (final playlist in playlistsOfKind(playlists, Playlist.kindLocal)) {
      final songs = await DatabaseHelper.instance.getSongsForPlaylist(playlist.id);
      if (songs.length >= 2) return playlist.id;
    }
    return null;
  }

  @override
  Future<bool> isMixerSupported() async {
    final mixer = context.read<HeardyMixerProvider>();
    await mixer.ensureReady();
    return mixer.supported;
  }

  @override
  Future<void> goTo(NavTabId? tab, GuidePlace? place, {String? playlistId}) async {
    final token = _guides.stepToken;
    Navigator.of(context, rootNavigator: true).popUntil((route) => route.isFirst);
    _closeGuidePanel();
    _selectPage(tab == null ? page : SkinPage.ofTab(tab), remember: false);
    final Route<void>? route;
    switch (place) {
      case null:
        return;
      case GuidePlace.nowPlaying:
        if (context.read<AudioPlayerHandler>().mediaItem.value == null) return;
        if (_skin.extraPages.contains(SkinPage.nowPlaying)) {
          _selectPage(SkinPage.nowPlaying, remember: false);
          return;
        }
        if (_contentNav.currentState != null) {
          _guideOpenedPanel = !_panelOpen;
          _setPanel(true);
          return;
        }
        route = nowPlayingRoute();
      case GuidePlace.statistics:
      case GuidePlace.library:
        final target = place == GuidePlace.library ? SkinPage.library : SkinPage.statistics;
        if (_skin.extraPages.contains(target)) {
          _selectPage(target, remember: false);
          return;
        }
        route = place == GuidePlace.statistics ? StatisticsScreen.route() : null;
      case GuidePlace.search:
        route = SearchScreen.route();
      case GuidePlace.mixer:
        route = HeardyMixerScreen.route();
      case GuidePlace.transitionPlaylist:
        route = playlistId == null
            ? null
            : playlistRoute(playlistId);
      case GuidePlace.transitions:
        route = await _transitionsRoute(playlistId);
    }
    if (route == null || !mounted || !_guides.active || _guides.stepToken != token) return;
    unawaited((_contentNav.currentState ?? Navigator.of(context)).push(route));
  }

  Future<Route<void>?> _transitionsRoute(String? playlistId) async {
    if (playlistId == null) return null;
    final name = context
        .read<MusicProvider>()
        .playlists
        .where((p) => p.id == playlistId)
        .map((p) => p.name)
        .firstOrNull;
    if (name == null) return null;
    final songs = await DatabaseHelper.instance.getSongsForPlaylist(playlistId);
    return PlaylistTransitionsScreen.route(playlistId: playlistId, playlistName: name, songs: songs);
  }

  @override
  void finish(NavTabId tab) => unawaited(goTo(tab, null));

  void _closeGuidePanel() {
    if (!_guideOpenedPanel) return;
    _guideOpenedPanel = false;
    _setPanel(false);
  }

  Future<void> _maybeShowAccountPrompt() async {
    final settings = context.read<SettingsProvider>();
    final auth = context.read<HeardyAuthProvider>();
    // Sin esto, `isLoaded` leería siempre el valor por defecto en un
    // callback de una sola pasada — el bug más probable de toda esta función.
    await settings.ensureLoaded();
    if (!mounted) return;

    final songCount = await DatabaseHelper.instance.getLibrarySongCount();
    if (!mounted) return;

    final show = shouldShowAccountPrompt(
      loaded: settings.isLoaded,
      seen: settings.accountPromptSeen,
      // `isSignedIn`, no `isReady`: quien se registró pero no verificó el
      // correo todavía ya aceptó la invitación, y `LoginScreen` se
      // auto-cierra al pasar a `isReady` — un popup compitiendo con esa
      // transición parpadearía.
      signedIn: auth.isSignedIn,
      songCount: songCount,
    );
    if (!show) return;

    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.accountPromptTitle),
        content: Text(l10n.accountPromptBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.accountPromptNotNow),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
            },
            child: Text(l10n.accountPromptCreateAccount),
          ),
        ],
      ),
    );
    // En TODAS las salidas (la X, tocar afuera, el botón atrás, y los dos
    // botones de arriba) — nunca sólo en "Ahora no".
    if (mounted) await context.read<SettingsProvider>().markAccountPromptSeen();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _guidePromptRetry?.cancel();
    _guides.detachHost(this);
    _tab.dispose();
    if (Platform.isWindows) DesktopTrayService.instance.dispose();
    super.dispose();
  }

  void _selectTab(NavTabId tab) => _selectPage(SkinPage.ofTab(tab));

  void _selectPage(SkinPage next, {bool remember = true}) {
    // En el escritorio, elegir una sección en la barra lateral también
    // vuelve a la raíz del contenido (si se estaba dentro de una playlist).
    _contentNav.currentState?.popUntil((route) => route.isFirst);
    _tab.value = next;
    final tab = next.tab;
    if (remember && tab != null) context.read<SettingsProvider>().rememberLastTab(tab);
    setState(() {
      // Con la letra expandida (o en modo cine), el panel ocupa toda la fila
      // y tapa el navegador de contenido (ver _buildDesktopLayout) — sin
      // esto, tocar "Ajustes" u otra sección de la barra lateral no cambiaba
      // nada a la vista porque la letra seguía tapándolo todo.
      _lyricsExpanded = false;
      _cinemaMode = false;
    });
  }

  int _badgeCount(NavTabId tab, int inboxCount, int downloadCount) => switch (tab) {
        NavTabId.inbox => inboxCount,
        NavTabId.add => downloadCount,
        _ => 0,
      };

  void _openPlaylist(String playlistId) {
    final nav = _contentNav.currentState;
    if (nav == null) {
      unawaited(Navigator.of(context).push(playlistRoute(playlistId)));
      return;
    }
    nav.popUntil((route) => route.isFirst);
    nav.pushNamed('/playlist', arguments: playlistId);
  }

  void _pushContentRoute(Route<void> route) {
    final nav = _contentNav.currentState;
    if (nav == null) {
      unawaited(Navigator.of(context).push(route));
      return;
    }
    // Con la letra expandida (o en modo cine) el panel tapa el navegador de
    // contenido: hay que contraerla para que la ruta sea visible.
    if (_lyricsExpanded || _cinemaMode) {
      setState(() {
        _lyricsExpanded = false;
        _cinemaMode = false;
      });
    }
    nav.push(route);
  }

  void _setPanel(bool open) {
    if (_panelOpen == open) return;
    setState(() {
      _panelOpen = open;
      // Sin el panel no hay dónde mostrar la letra expandida ni el modo cine.
      if (!open) {
        _lyricsExpanded = false;
        _cinemaMode = false;
      }
    });
  }

  void _setLyricsExpanded(bool expanded) {
    if (_lyricsExpanded == expanded) return;
    setState(() {
      _lyricsExpanded = expanded;
      // El modo cine sólo tiene sentido con la letra expandida (es el layout
      // que reemplaza) — contraer la letra sin esto dejaba el modo cine
      // "encendido" pero invisible, listo para reaparecer a medias la
      // próxima vez que se expandiera.
      if (!expanded) _cinemaMode = false;
    });
  }

  void _setCinemaMode(bool cinema) {
    if (_cinemaMode == cinema) return;
    setState(() => _cinemaMode = cinema);
  }

  HeardySkin get _skin => context.read<SkinProvider?>()?.skin ?? const OriginalSkin();

  SkinPage _initialPage() {
    final page = SkinPage.ofTab(context.read<SettingsProvider>().initialTab);
    final pages = _skin.navPages;
    return pages.isEmpty || pages.contains(page) ? page : pages.first;
  }

  // --- SkinShell ---

  @override
  bool get isDesktop => isDesktopLayout(MediaQuery.sizeOf(context).width);

  /// La sección elegida puede ser de otro tema: al cambiar a uno que no la
  /// tiene se muestra Inicio, y al volver sigue donde estaba.
  @override
  SkinPage get page => resolveSkinPage(_tab.value, _skin.extraPages);

  @override
  void selectPage(SkinPage page) => _selectPage(page);

  @override
  int badgeOf(SkinPage page) {
    final tab = page.tab;
    return tab == null
        ? 0
        : _badgeCount(tab, context.read<MusicProvider>().inboxCount, context.read<DownloadProvider>().pendingCount);
  }

  @override
  void openPlaylist(String playlistId) => _openPlaylist(playlistId);

  @override
  void push(Route<void> route) => _pushContentRoute(route);

  @override
  void openNowPlaying() {
    if (_skin.extraPages.contains(SkinPage.nowPlaying)) {
      _selectPage(SkinPage.nowPlaying);
    } else if (isDesktop) {
      _setPanel(true);
    } else {
      unawaited(Navigator.of(context).push(nowPlayingRoute()));
    }
  }

  @override
  bool get panelOpen => _panelOpen;

  @override
  void setPanelOpen(bool open) => _setPanel(open);

  @override
  void openStatistics() {
    if (_skin.extraPages.contains(SkinPage.statistics)) {
      _selectPage(SkinPage.statistics);
    } else {
      _pushContentRoute(StatisticsScreen.route());
    }
  }

  /// La primera vez que se usa un tema se ofrece su guía; nunca se impone.
  Future<void> _offerSkinGuide() async {
    final skins = context.read<SkinProvider?>();
    if (skins == null || _offeringGuide || !skins.shouldOfferGuide || _guides.active) return;
    _offeringGuide = true;
    try {
      // Deja ver el tema recién puesto antes de preguntar.
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      if (!mounted || !skins.shouldOfferGuide || _guides.active || hasModal) return;
      final skin = skins.skin;
      final wants = await showSkinGuidePrompt(context, skin);
      if (!mounted) return;
      await skins.markGuideOffered(skin.id);
      if (wants && mounted && skins.id == skin.id) await _guides.startGuide(skin.guides.first);
    } finally {
      _offeringGuide = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Red de seguridad además del foreground service: si igual se congeló o
    // mató el proceso mientras la app estaba en segundo plano (el service no
    // es garantía absoluta en todos los fabricantes/versiones de Android),
    // volver a primer plano es una señal razonable de "puede que haya que
    // retomar la cola" — igual que ya se hace en el arranque en frío
    // (main.dart), sin necesidad de un polling propio.
    final downloadProvider = context.read<DownloadProvider>();
    downloadProvider.processQueue();
    downloadProvider.retryPendingImports();
    // Estrangulado por dentro (1 h) — ver NotificationsProvider.onAppResumed.
    context.read<NotificationsProvider>().onAppResumed();
  }

  @override
  Widget build(BuildContext context) {
    // Suscribirse a SettingsProvider para redibujar instantáneamente cuando cambie el tema/idioma
    Provider.of<SettingsProvider>(context);
    final inboxCount = context.watch<MusicProvider>().inboxCount;
    // pendingCount ya cuenta el trabajo que se está descargando ahora mismo:
    // sigue en download_queue (la fila SQLite) hasta que termina, y el
    // provider sólo refresca su lista en memoria al principio de cada
    // iteración del bucle — así que sumarle +1 por "current" lo contaría dos
    // veces.
    final downloadCount = context.watch<DownloadProvider>().pendingCount;
    final skin = context.watch<SkinProvider?>()?.skin ?? const OriginalSkin();
    if (context.read<SkinProvider?>()?.shouldOfferGuide ?? false) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && context.read<SettingsProvider>().guidePromptAnswered) unawaited(_offerSkinGuide());
      });
    }
    final width = MediaQuery.sizeOf(context).width;
    // Una sección a la que el tema llega por fuera de su barra (p. ej. Ajustes
    // desde un icono) se cierra con el botón atrás.
    final backToStart = skin.navPages.isNotEmpty && !skin.navPages.contains(page);

    // Con el gesto de atrás predictivo, sin esto Android cerraría la app desde
    // la raíz sin avisar a la guía (ver GuideController.didPopRoute).
    return PopScope(
      canPop: !context.select<GuideController, bool>((g) => g.active) && !backToStart,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && backToStart && !_guides.active) _selectPage(skin.navPages.first);
      },
      child: SkinShellScope(
        shell: this,
        revision: (page, inboxCount, downloadCount, _panelOpen, width),
        child: ValueListenableBuilder<bool>(
        valueListenable: DesktopMiniModeService.instance.isMini,
        builder: (context, isMini, _) {
          if (isMini) return const DesktopMiniPlayerView();
          return isDesktopLayout(width)
              ? _buildDesktopLayout(context, skin, width, inboxCount, downloadCount)
              : skin.mobileShell(context, this, _buildPages(skin)) ??
                  _buildMobileLayout(context, skin, inboxCount, downloadCount);
        },
      )),
    );
  }

  /// Tres columnas: barra lateral de navegación + playlists a la izquierda,
  /// el contenido (con su propio `Navigator`, para que abrir una playlist no
  /// tape la barra lateral ni el panel) con la barra de reproducción debajo,
  /// y al lado elegido, cuando está abierto, el panel de "reproduciendo ahora"
  /// a un tercio de la ventana — ver W3 del plan de escritorio.
  Widget _buildDesktopLayout(
    BuildContext context,
    HeardySkin skin,
    double width,
    int inboxCount,
    int downloadCount,
  ) {
    final custom = skin.desktopShell(context, this, _buildContentNavigator());
    if (custom != null) {
      return DesktopShellScope(
        panelOpen: _panelOpen,
        openNowPlaying: () => _setPanel(true),
        toggleNowPlaying: () => _setPanel(!_panelOpen),
        openPlaylist: _openPlaylist,
        child: custom,
      );
    }
    final spec = desktopLayoutFor(width: width, panelOpen: _panelOpen);
    // El modo cine tapa TODO, barra lateral incluida — es la idea de "sólo
    // letra y carátula" llevada a la ventana entera, no sólo al contenido.
    // Salir sigue siendo posible sin la barra: el botón de modo cine, el de
    // contraer letra, o el de cerrar el panel, todos dentro del propio panel.
    final cinemaFullscreen = _panelOpen && _lyricsExpanded && _cinemaMode;
    return DesktopShellScope(
      panelOpen: _panelOpen,
      openNowPlaying: () => _setPanel(true),
      toggleNowPlaying: () => _setPanel(!_panelOpen),
      openPlaylist: _openPlaylist,
      child: Scaffold(
        body: Container(
          decoration: AppTheme.gradientScaffold(),
          child: Row(
            // `stretch` es lo que le da altura real a las columnas.
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!cinemaFullscreen) ...[
                SizedBox(
                  width: spec.sidebarWidth,
                  child: skin.desktopSidebar(context, this) ?? _DesktopSidebar(
                    order: context.read<SettingsProvider>().navTabOrder,
                    selected: currentTab,
                    badgeCount: (tab) => _badgeCount(tab, inboxCount, downloadCount),
                    onSelect: _selectTab,
                    onOpenPlaylist: _openPlaylist,
                  ),
                ),
                VerticalDivider(width: 1, color: AppColors.divider),
              ],
              // Con la letra expandida, el panel deja de compartir la fila
              // con el navegador de contenido y la barra de reproducción:
              // se queda con todo el ancho que sobra (letra 2/3 + info 1/3,
              // repartido dentro del propio panel).
              if (_panelOpen && _lyricsExpanded)
                Expanded(
                  child: DesktopNowPlayingPanel(
                    onClose: () => _setPanel(false),
                    onOpenPlaylist: _openPlaylist,
                    onPushContentRoute: _pushContentRoute,
                    lyricsExpanded: true,
                    onToggleLyricsExpanded: () => _setLyricsExpanded(false),
                    cinemaMode: _cinemaMode,
                    onToggleCinemaMode: () => _setCinemaMode(!_cinemaMode),
                  ),
                )
              else
                ...arrangeDesktopColumns<Widget>(
                  context.read<SettingsProvider>().desktopPanelSide,
                  content: Expanded(
                    child: Column(
                      children: [
                        Expanded(child: _buildContentNavigator()),
                        skin.desktopPlaybackBar(context, this) ?? DesktopPlaybackBar(
                          panelOpen: _panelOpen,
                          onTogglePanel: () => _setPanel(!_panelOpen),
                        ),
                      ],
                    ),
                  ),
                  divider: VerticalDivider(width: 1, color: AppColors.divider),
                  panel: _panelOpen
                      ? SizedBox(
                          width: spec.panelWidth,
                          child: skin.desktopNowPlayingPanel(context, this) ?? DesktopNowPlayingPanel(
                            onClose: () => _setPanel(false),
                            onOpenPlaylist: _openPlaylist,
                            onPushContentRoute: _pushContentRoute,
                            onToggleLyricsExpanded: () => _setLyricsExpanded(true),
                          ),
                        )
                      : null,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContentNavigator() {
    return Navigator(
      key: _contentNav,
      onGenerateRoute: (settings) {
        if (settings.name == '/playlist' && settings.arguments is String) {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => PlaylistPage(playlistId: settings.arguments as String),
          );
        }
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => ValueListenableBuilder<SkinPage>(
            valueListenable: _tab,
            builder: (context, _, __) => _buildPages(context.watch<SkinProvider?>()?.skin ?? const OriginalSkin()),
          ),
        );
      },
    );
  }

  /// El diseño de siempre, el de teléfono: pestañas abajo y contenido
  /// centrado con ancho máximo. Es lo que ve Android, sin cambios.
  Widget _buildMobileLayout(
    BuildContext context,
    HeardySkin skin,
    int inboxCount,
    int downloadCount,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final order = context.read<SettingsProvider>().navTabOrder;
    final navigationColor = context.select<SettingsProvider, Color?>(
      (s) => s.areaColor(ColorArea.navigation),
    );
    return Scaffold(
      body: Container(
        decoration: AppTheme.gradientScaffold(),
        // Centrado con ancho máximo — la interfaz está pensada para un
        // teléfono (~360-430dp). En una ventana de escritorio angosta, esto
        // la centra en vez de estirarla; en una pantalla de teléfono real el
        // ancho disponible ya es menor que el máximo, así que no cambia nada.
        child: MaxWidthCenter(
          child: Stack(
            children: [
              _buildPages(skin),
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: MiniPlayer(),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: navigationThemeWithOverride(
          NavigationBarTheme.of(context),
          navigationColor,
        ),
        child: MaxWidthCenter(
          stretchHeight: false,
          child: GuideTarget(GuideTargetId.navigation, child: NavigationBar(
            selectedIndex: navBarIndexOf(order, currentTab),
            onDestinationSelected: (index) => _selectTab(order[index]),
            height: 68,
            destinations: navBarDestinations(
              l10n,
              order,
              badgeCount: (tab) => _badgeCount(tab, inboxCount, downloadCount),
            ),
          )),
        ),
      ),
    );
  }

  /// Las pantallas, compartidas por los dos diseños — un solo
  /// `IndexedStack` para que cambiar de sección (o de diseño al
  /// redimensionar la ventana) no pierda el estado de ninguna.
  Widget _buildPages(HeardySkin skin) {
    final current = resolveSkinPage(_tab.value, skin.extraPages);
    // Las cinco de siempre van primero y en orden fijo: cambiar de tema sólo
    // añade o quita del final, y las que no cambian de dibujo conservan su
    // estado.
    final pages = [
      for (final page in SkinPage.values)
        if (page.tab != null || skin.extraPages.contains(page)) page,
    ];
    return ServerCapacityGate(
      key: _pagesKey,
      child: IndexedStack(
        index: pages.indexOf(current),
        children: [
          for (final page in pages)
            KeyedSubtree(
              key: ValueKey(page),
              child: SkinSlot(
                skinned: (context, skin) => skin.page(context, page, active: page == current),
                original: (_) => _originalPage(page, active: page == current),
              ),
            ),
        ],
      ),
    );
  }

  Widget _originalPage(SkinPage page, {required bool active}) => switch (page) {
        SkinPage.home || SkinPage.library => const HomeScreen(),
        SkinPage.inbox => const InboxScreen(),
        // No es const (Fase 8: toma un SpotifyService inyectable para tests).
        SkinPage.add => ImportScreen(),
        SkinPage.explore => ExploreScreen(active: active),
        SkinPage.settings => const SettingsScreen(),
        SkinPage.nowPlaying => const NowPlayingScreen(),
        SkinPage.statistics => const StatisticsScreen(embedded: true),
      };
}

/// Barra lateral del diseño de escritorio: las mismas cinco secciones que la
/// barra inferior del teléfono, en vertical, más la lista de playlists
/// siempre a mano (lo que en el teléfono exige entrar a Inicio primero).
class _DesktopSidebar extends StatelessWidget {
  final List<NavTabId> order;
  final NavTabId selected;
  final int Function(NavTabId tab) badgeCount;
  final ValueChanged<NavTabId> onSelect;
  final ValueChanged<String> onOpenPlaylist;

  const _DesktopSidebar({
    required this.order,
    required this.selected,
    required this.badgeCount,
    required this.onSelect,
    required this.onOpenPlaylist,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final playlists = context.watch<MusicProvider>().playlists;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
          child: Row(
            children: [
              Icon(
                Icons.graphic_eq_rounded,
                color: AppTheme.primaryLight,
                size: 22,
              ),
              const SizedBox(width: 10),
              Text(
                'Heardy',
                style: TextStyle(
                  color: AppColors.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
        GuideTarget(
          GuideTargetId.navigation,
          child: Column(
            children: [
              for (final tab in order)
                _SidebarItem(
                  icon: navTabDef(tab).icon,
                  selectedIcon: navTabDef(tab).selectedIcon,
                  label: navTabDef(tab).label(l10n),
                  badgeCount: badgeCount(tab),
                  selected: selected == tab,
                  onTap: () => onSelect(tab),
                ),
            ],
          ),
        ),
        Divider(
          height: 28,
          indent: 20,
          endIndent: 20,
          color: AppColors.divider,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            l10n.homeTitle.toUpperCase(),
            style: TextStyle(
              color: AppColors.ink(0.45),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
        ),
        Expanded(
          child: playlists.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    l10n.homeEmptyTitle,
                    style: TextStyle(
                      color: AppColors.ink(0.35),
                      fontSize: 12,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 12),
                  itemCount: playlists.length,
                  itemBuilder: (context, index) {
                    final playlist = playlists[index];
                    return ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      leading: Icon(
                        Icons.queue_music_rounded,
                        size: 18,
                        color: AppColors.ink(0.5),
                      ),
                      title: Text(
                        playlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.ink(0.8),
                          fontSize: 13,
                        ),
                      ),
                      onTap: () => onOpenPlaylist(playlist.id),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int badgeCount;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? resolveAreaColor(
            context.select<SettingsProvider, Color?>(
              (s) => s.areaColor(ColorArea.navigation),
            ),
            AppTheme.primaryLight,
          )
        : AppColors.ink(0.75);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: selected
            ? AppColors.ink(0.07)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Badge(
                  isLabelVisible: badgeCount > 0,
                  label: Text('$badgeCount'),
                  child: Icon(
                    selected ? selectedIcon : icon,
                    size: 20,
                    color: color,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
