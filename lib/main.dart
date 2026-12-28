import 'dart:async';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path_provider/path_provider.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:window_manager/window_manager.dart';

import 'services/database_helper.dart';
import 'services/transition_playback.dart';
import 'services/artist_photo_cache.dart';
import 'services/audio_effects_service.dart';
import 'services/audio_player_handler.dart';
import 'services/cloud_source.dart';
import 'services/download_service.dart';
import 'services/device_download_source.dart';
import 'services/download_source.dart';
import 'models/explore.dart' show deviceExploreCountry;
import 'services/explore_logic.dart';
import 'services/heardy_cloud_source.dart';
import 'services/official_server.dart';
import 'services/server_pool.dart';
import 'services/stream_resolver.dart';
import 'services/ytdlp_local_client.dart';
import 'services/ytdlp_local_stream_resolver.dart';
import 'services/incoming_audio_service.dart';
import 'services/ytdlp_server_source.dart';
import 'services/system_notifications.dart';
import 'providers/auth_provider.dart';
import 'providers/cloud_library_provider.dart';
import 'providers/download_provider.dart';
import 'providers/explore_provider.dart';
import 'providers/followed_artists_provider.dart';
import 'providers/heardy_mixer_provider.dart';
import 'providers/music_provider.dart';
import 'providers/playlist_transitions_provider.dart';
import 'services/transition/platform/transition_environment.dart';
import 'providers/notifications_provider.dart';
import 'providers/update_gate_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/folder_sync_provider.dart';
import 'providers/lan_sync_provider.dart';
import 'services/folder_sync_service.dart';
import 'services/library_storage.dart';
import 'providers/sync_provider.dart';
import 'screens/incoming_audio_flow.dart';
import 'screens/legal_screen.dart';
import 'screens/update_required_screen.dart';
import 'screens/main_shell_screen.dart';
import 'screens/playlist_page.dart';
import 'services/desktop_layout.dart';
import 'services/desktop_shortcuts.dart';
import 'services/desktop_taskbar_service.dart';
import 'services/desktop_title_bar.dart';
import 'services/desktop_tray_service.dart';
import 'theme/app_fonts.dart';
import 'services/mix/platform/mix_licenses.dart';
import 'services/mix/platform/mixer_environment.dart';
import 'services/mix/mix_library.dart';
import 'screens/mixes_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/desktop_title_bar.dart';
import 'package:heardy/services/app_log.dart';
import 'providers/guide_controller.dart';
import 'providers/skin_provider.dart';
import 'skins/skin_registry.dart';
import 'skins/skin_slot.dart';
import 'skins/skin_transition.dart';
import 'widgets/guide_overlay.dart';
import 'package:heardy/services/exit_diagnostics.dart';
import 'package:heardy/services/run_once_on_resume.dart';

/// `true` en Windows/Linux/macOS. Todo lo que sólo existe en el APK Android
/// (SAF, notificación de reproducción, tarea en primer plano, cuenta vía
/// Firebase) se guarda detrás de este flag — ver el plan de escritorio,
/// fase W0/W2. La reproducción/base de datos/UI locales son Dart puro y no
/// necesitan ninguna de estas guardas.
bool get _isDesktop => Platform.isWindows || Platform.isLinux || Platform.isMacOS;

/// Sólo Windows: botones de miniatura + teclas multimedia globales.
DesktopTaskbarService? taskbarService;

/// `path_provider_windows` arma la carpeta de datos por usuario
/// (`getApplicationSupportDirectory`) como `%APPDATA%\<CompanyName>\
/// <ProductName>`, leyendo esos dos campos directamente del recurso
/// VERSIONINFO del propio `.exe` — ver `_getApplicationSpecificSubdirectory`
/// en el paquete. `windows/runner/Runner.rc` cambió esos valores (de
/// "com.heardy"/"heardy" a "Vainastech"/"Heardy") para corregir un falso
/// positivo de VirusTotal en el instalador; el efecto secundario, no
/// anticipado hasta que se reprodujo en vivo, es que cualquier build con esa
/// identidad nueva abre una carpeta completamente distinta la primera vez —
/// vacía — perdiendo en apariencia toda la biblioteca, ajustes e historial
/// del usuario (que siguen intactos en la carpeta vieja, sólo que la app ya
/// no mira ahí). Se corrige una sola vez por máquina: si la carpeta nueva
/// todavía no tiene el marcador de esta migración, se copia encima el
/// contenido de la carpeta vieja (si existe) antes de abrir la base de
/// datos — después de la primera vez, el marcador evita que una migración
/// tardía pise cambios reales ya hechos bajo la identidad nueva. No migra
/// las cachés de carátula/letra/traducción (`getApplicationDocumentsDirectory`):
/// son recalculables, no una pérdida real.
Future<void> _migrateLegacyWindowsDataDir(Directory newSupportDir) async {
  final marker = File(p.join(newSupportDir.path, '.legacy_migration_done'));
  if (await marker.exists()) return;

  final legacyDir = Directory(
    p.join(newSupportDir.parent.parent.path, 'com.heardy', 'heardy'),
  );
  if (await legacyDir.exists()) {
    await newSupportDir.create(recursive: true);
    await for (final entity in legacyDir.list()) {
      if (entity is File) {
        await entity.copy(p.join(newSupportDir.path, p.basename(entity.path)));
      }
    }
    appLog('Migración: copiados los datos de ${legacyDir.path} a ${newSupportDir.path}');
  }

  await newSupportDir.create(recursive: true);
  await marker.writeAsString(DateTime.now().toIso8601String());
}

/// Consulta del manejador para las transiciones de playlist: sólo si la
/// playlist las tiene activas y el par fue preparado o guardado por el usuario;
/// renderiza (o recupera de la caché) su clip. Nunca analiza ni sugiere. Nunca lanza.
Future<TransitionPlayback?> Function(String, String, String) _transitionLookupFor(PlaylistTransitionsProvider provider) {
  final loaded = <String>{};
  return (playlistId, fromId, toId) async {
    try {
      final db = DatabaseHelper.instance;
      if (loaded.add(playlistId)) await provider.load(playlistId, await db.getSongsForPlaylist(playlistId));
      if (!provider.isEnabled(playlistId)) return null;
      final from = await db.getSongById(fromId);
      final to = await db.getSongById(toId);
      if (from == null || to == null) return null;
      final pair = TransitionPair(from, to);
      if (!pair.eligible) return null;
      final clip = await provider.playbackClipFor(playlistId, pair);
      if (clip == null) return null;
      final info = clip.info;
      return TransitionPlayback(
        clipPath: clip.wavPath,
        clipSec: info.clipSec,
        clipStartInOutgoingSec: info.clipStartInOutgoingSec,
        handoverInClipSec: info.handoverInClipSec,
        handoverInIncomingSec: info.handoverInIncomingSec,
        overlapStartInClipSec: info.overlapStartInClipSec,
      );
    } catch (e) {
      print('Transición: no se pudo preparar el clip (${e.runtimeType})');
      return null;
    }
  };
}

/// Avisos del sistema: prepara el plugin y atiende el toque que arrancó la app.
/// Nunca lanza ni espera sin límite: sin esto la app abre igual, y `main()`
/// puede estar corriendo sin ninguna Activity (ver [RunOnceOnResume]).
Future<void> _initLocalNotifications() async {
  const timeout = Duration(seconds: 5);
  try {
    // A fresh instance is enough: flutter_local_notifications initializes the
    // plugin platform-wide, so any other instance (e.g. AudioPlayerHandler's
    // own for playback-error notifications) shares this same initialization.
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin
        .initialize(
          const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          ),
          // Toque en primer plano, o que trae la app de fondo — cubre los
          // botones de "descargar"/"ver" de la notificación de versión nueva
          // (`NotificationsProvider`/`system_notifications.dart`), marcados
          // `showsUserInterface: true` justo para que este callback sea el que
          // siempre corre, nunca uno en un isolate de segundo plano.
          onDidReceiveNotificationResponse: (response) {
            handleSystemNotificationTap(response.actionId ?? response.payload);
          },
        )
        .timeout(timeout);
    // El caso que el callback de arriba no cubre: la app estaba
    // completamente cerrada y el toque en la notificación es lo que la
    // arrancó. `initialize()` ya devolvió antes de que hubiera nada
    // escuchando, así que hay que revisar esto aparte.
    final launchDetails = await plugin.getNotificationAppLaunchDetails().timeout(timeout);
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      final response = launchDetails!.notificationResponse;
      handleSystemNotificationTap(response?.actionId ?? response?.payload);
    }
  } catch (e) {
    appLog('Notificaciones locales no disponibles (${e.runtimeType})');
  }
}

/// Sin una Activity visible el plugin de permisos responde con un error.
Future<void> _requestNotificationPermission() async {
  try {
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }
  } catch (e) {
    appLog('No se pudo pedir el permiso de notificaciones (${e.runtimeType})');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  SkinRegistry.registerLicenses();
  registerMixLicenses();

  // `sqflite` no tiene motor propio de base de datos en escritorio (a
  // diferencia de Android/iOS, que traen SQLite del sistema): hay que
  // sustituir `databaseFactory` por la implementación FFI antes de la
  // primera llamada a `DatabaseHelper` — ver W2 del plan de escritorio.
  if (_isDesktop) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Sin esto, `getDatabasesPath()` por defecto de `sqflite_common_ffi`
    // resuelve relativo al directorio de trabajo actual
    // (`<cwd>/.dart_tool/sqflite_common_ffi/databases`) — inofensivo en
    // `flutter test`, pero un bug real en la app instalada: un `.exe`
    // lanzado desde `C:\Program Files\Heardy\` escribiría ahí (no
    // necesariamente escribible sin admin, y el desinstalador nunca lo ve
    // porque Inno Setup no sabe que existe). Verificado en vivo con un
    // instalar/desinstalar real (W4) — el archivo sobrevivía a la
    // desinstalación. `getApplicationSupportDirectory()` es la carpeta de
    // datos de la app por usuario (en Windows, `%APPDATA%\Heardy`).
    final supportDir = await getApplicationSupportDirectory();
    if (Platform.isWindows) await _migrateLegacyWindowsDataDir(supportDir);
    await databaseFactory.setDatabasesPath(supportDir.path);

    // Backend de reproducción de escritorio: libmpv vía just_audio_media_kit
    // (ver en pubspec.yaml por qué no just_audio_windows). Tiene que
    // registrarse antes de crear el primer `AudioPlayer`.
    JustAudioMediaKit.title = 'Heardy';
    JustAudioMediaKit.ensureInitialized();

    // Barra de título propia (widgets/desktop_title_bar.dart): se oculta
    // sólo la franja nativa de arriba, el marco se conserva (redimensionar
    // desde los bordes, ajustar a los lados y arrastrar siguen siendo del
    // sistema). La ventana se muestra cuando el primer frame está listo,
    // no antes, para no ver un rectángulo vacío mientras arranca Flutter.
    await windowManager.ensureInitialized();
    // El mínimo tiene que quedar claramente por encima de `desktopBreakpoint`
    // (900, en desktop_layout.dart): con los dos iguales, el ancho mínimo
    // permitido caía justo en el borde del quiebre de diseño y la ventana
    // más chica posible ya se veía apretada como el layout de teléfono en
    // vez del de tres columnas.
    const windowOptions = WindowOptions(
      title: 'Heardy',
      minimumSize: desktopMinimumWindowSize,
      titleBarStyle: TitleBarStyle.hidden,
    );
    windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
    // La bandeja del sistema (DesktopTrayService.init) se engancha en
    // main_shell_screen.dart, no acá: necesita un BuildContext para pedir los
    // textos ya traducidos del menú, y a esta altura del arranque todavía no
    // existe ninguno.
  }

  if (Platform.isAndroid) {
    // Requisito de flutter_foreground_task para poder mandar/recibir datos
    // entre el isolate del servicio y la UI — no se usa ese canal acá (el
    // TaskHandler de descargas no hace nada por sí mismo, ver
    // download_foreground_service.dart), pero hay que llamarlo igual antes de
    // arrancar cualquier servicio. El plugin no declara soporte de
    // escritorio: llamarlo ahí lanzaría en tiempo de ejecución.
    FlutterForegroundTask.initCommunicationPort();
  }

  await DatabaseHelper.instance.database;

  if (Platform.isAndroid) {
    // Fase 2 del plan de seguridad: identidad por cuenta real (Firebase Auth)
    // en vez de la clave de API única compilada en el binario. Sin opciones
    // explícitas: app Android-only, `android/app/google-services.json` (vía
    // el plugin de Gradle) ya deja todo lo que el SDK necesita.
    //
    // Firebase Auth NO se usa en escritorio (Hallazgo 3 del plan de
    // escritorio: Google no lo considera apto para producción en Windows) —
    // la cuenta en el PC, cuando llegue (fase W5), hablará con la API REST
    // de Firebase Auth por HTTP en vez de este SDK, sin necesitar
    // `Firebase.initializeApp()` en absoluto.
    await Firebase.initializeApp();
    await _initLocalNotifications();
  }

  // `audio_service` no declara soporte de escritorio. `AudioService.init()`
  // es lo único de ese paquete que es específico de plataforma (notificación,
  // pantalla de bloqueo, sesión de medios) — `BaseAudioHandler`, `MediaItem`
  // y `PlaybackState` son Dart puro, así que en escritorio basta con
  // construir el handler directamente y perder los controles del sistema
  // operativo (recuperables más adelante con `smtc_windows`, fase W2+).
  final AudioPlayerHandler audioHandler = Platform.isAndroid
      ? await AudioService.init(
          builder: () => AudioPlayerHandler(),
          config: const AudioServiceConfig(
            androidNotificationChannelId: 'com.heardy.app.audio',
            androidNotificationChannelName: 'Heardy Playback',
            androidNotificationOngoing: true,
            androidShowNotificationBadge: true,
            artDownscaleWidth: 300,
            artDownscaleHeight: 300,
          ),
        )
      : AudioPlayerHandler();

  if (Platform.isWindows) {
    taskbarService = DesktopTaskbarService(playback: HandlerTaskbarPlayback(audioHandler));
    await taskbarService!.init();
  }

  final musicProvider = MusicProvider();
  final settingsProvider = SettingsProvider();
  // Firebase Auth (el SDK) no corre en escritorio (Hallazgo 3 del plan de
  // escritorio) — `HeardyAuthProvider.rest()` habla la misma API por HTTP
  // (W5). La cuenta sigue siendo opcional ahí igual que en Android: las
  // únicas pantallas que la leen (Import/Search) ya saben quedarse
  // inactivas sin sesión.
  final authProvider =
      Platform.isAndroid ? HeardyAuthProvider() : HeardyAuthProvider.rest();

  // Descargar, buscar y resolver corren en el dispositivo (NewPipeExtractor en
  // Android, yt-dlp.exe en Windows): sin sesión, sin cupo y sin servidor. La
  // fuente del servidor queda sólo para Explorar, que `DeviceDownloadSource`
  // le delega. Lee la configuración por closures, no por copia: iniciar o
  // cerrar sesión tiene efecto inmediato. Explorar no exige cuenta: sin sesión,
  // o con el correo sin verificar (el servidor respondería 403), va sin token.
  final serverPool = ServerPool(OfficialServer.urls);
  final serverSource = YtdlpServerSource(
    baseUrl: () => settingsProvider.downloadServerUrl,
    authToken: () async => authProvider.isReady ? await authProvider.idToken() : null,
    pool: serverPool,
  );
  String? ytdlpPath;
  if (Platform.isWindows) {
    ytdlpPath = await prepareWindowsYtdlp();
    configureWindowsStreaming(ytdlpPath);
    // -U compite por CPU/red con la primera resolución: se pospone.
    final path = ytdlpPath;
    if (path != null) {
      unawaited(Future<void>.delayed(const Duration(minutes: 3), () => maybeUpdateYtdlp(path)));
    }
  }
  final DeviceBackend deviceBackend = Platform.isAndroid
      ? AndroidDeviceBackend()
      : (ytdlpPath != null ? WindowsDeviceBackend(YtdlpLocalClient(ytdlpPath)) : const UnavailableDeviceBackend());
  final DownloadSource downloadSource = DeviceDownloadSource(backend: deviceBackend, explore: serverSource);
  final downloadProvider = DownloadProvider(
    service: DownloadService(
      source: downloadSource,
      playingSongId: () => audioHandler.mediaItem.value?.id,
    ),
    source: downloadSource,
    // Así se entera la biblioteca de una descarga nueva sin que
    // DownloadProvider tenga que conocer a MusicProvider.
    onDownloadComplete: (playlistId) async {
      await musicProvider.loadPlaylists();
      if (playlistId != inboxDownloadTarget) {
        await musicProvider.loadSongsForPlaylist(
          playlistId,
          updateCurrent: musicProvider.currentPlaylistId == playlistId,
        );
      }
      await musicProvider.refreshInboxCount();
      musicProvider.notifyLibraryChanged();
    },
  );

  // Misma base/autenticación que el servidor de descargas — una sola
  // instancia del servidor, dos superficies (`DownloadSource`, `CloudSource`).
  final CloudSource cloudSource = HeardyCloudSource(
    baseUrl: () => settingsProvider.downloadServerUrl,
    authToken: () => authProvider.idToken(),
    pool: serverPool,
  );
  final syncProvider = SyncProvider(
    source: cloudSource,
    shareNowPlayingEnabled: () => settingsProvider.shareNowPlaying,
  );
  syncProvider.attachPlayback(audioHandler);
  // Las playlists online que una sincronización trae de la nube aparecen sin
  // reiniciar la app.
  bindOnlinePlaylistsRefresh(syncProvider, () async {
    await musicProvider.loadPlaylists();
    musicProvider.notifyLibraryChanged();
  });
  final followedArtistsProvider = FollowedArtistsProvider()..load();
  // Los servicios del Mixer (bibliotecas nativas, rutas) se crean al abrirlo.
  final heardyMixerProvider = HeardyMixerProvider(
    services: createHeardyMixerServices,
    source: downloadSource,
    coverMaker: fusedMixCoverMaker(),
  );
  final playlistTransitionsProvider = PlaylistTransitionsProvider(service: createTransitionService);
  final MixLibrary mixLibrary = LocalMixLibrary(
    saver: DownloadService(
      source: downloadSource,
      playingSongId: () => audioHandler.mediaItem.value?.id,
    ).importPrivateAudio,
  );
  // Quien recibe archivos de otras apps o los importa a mano: una canción
  // corriente de la biblioteca, sea cual sea el camino por el que llegó.
  final ExternalAudioImporter externalAudioImporter = DownloadService(
    source: downloadSource,
    playingSongId: () => audioHandler.mediaItem.value?.id,
  ).importExternalAudio;
  final incomingAudioService = IncomingAudioService();
  registerMixesSection();
  bindCloudFollowsRefresh(syncProvider, followedArtistsProvider.load);
  final folderSyncProvider = FolderSyncProvider(
    libraryRoot: () => musicProvider.libraryRootUri,
    onImported: () async {
      await musicProvider.loadPlaylists();
      await musicProvider.refreshInboxCount();
      musicProvider.notifyLibraryChanged();
    },
  );
  bindImportedFollowsRefresh(folderSyncProvider, followedArtistsProvider.load);
  final lanSyncProvider = LanSyncProvider(
    folderService: (deviceId, label) => FolderSyncService(
      storage: defaultLibraryStorage(),
      deviceId: deviceId,
      deviceLabel: label,
      onFollowedArtistsChanged: followedArtistsProvider.load,
    ),
    onImported: () async {
      await musicProvider.loadPlaylists();
      await musicProvider.refreshInboxCount();
      musicProvider.notifyLibraryChanged();
    },
  );
  // Se carga antes de `runApp` para que un bloqueo ya conocido se vea en el
  // primer fotograma, aun sin red.
  // También antes de `runApp`: el primer fotograma ya sale con el tema elegido.
  final skinProvider = SkinProvider();
  await skinProvider.ensureLoaded();
  final updateGateProvider = UpdateGateProvider();
  await updateGateProvider.load();
  updateGateProvider.attachBackGuard();
  final guideController = GuideController(
    onCompleted: settingsProvider.markGuideCompleted,
    onSkinGuideCompleted: skinProvider.markGuideCompleted,
  )..attachBackGuard();
  final notificationsProvider = NotificationsProvider(
    cloudSource: cloudSource,
    language: () => settingsProvider.language,
    updateGate: updateGateProvider,
  );
  final audioEffectsService = AudioEffectsService(
    androidSessionIds: audioHandler.player.androidAudioSessionIdStream,
    trackPaths: audioHandler.mediaItem.map((item) {
      if (item == null || item.extras?['isStream'] == true) return null;
      final path = item.extras?['filePath'] as String?;
      return (path == null || path.isEmpty) ? null : path;
    }).distinct(),
  );
  audioHandler.onCrossfadeVoiceReady = audioEffectsService.reapplyEqualizer;
  audioHandler.restoreSession = () => musicProvider.restorePlaybackState(audioHandler);
  audioHandler.transitionLookup = _transitionLookupFor(playlistTransitionsProvider);

  final StreamResolver streamResolver = Platform.isWindows
      ? CachingStreamResolver(WindowsYtdlpStreamResolver(ytdlpPath ?? ''))
      : defaultStreamResolver();

  runApp(
    MultiProvider(
      providers: [
        Provider<AudioPlayerHandler>.value(value: audioHandler),
        Provider<ServerPool>.value(value: serverPool),
        Provider<DownloadSource>.value(value: downloadSource),
        Provider<MixLibrary>.value(value: mixLibrary),
        Provider<ExternalAudioImporter>.value(value: externalAudioImporter),
        Provider<StreamResolver>.value(value: TimeoutStreamResolver(streamResolver)),
        Provider<CloudSource>.value(value: cloudSource),
        Provider<ArtistPhotoCache>.value(
          value: ArtistPhotoCache(
            search: downloadSource.exploreArtistSearch,
            isAvailable: () => settingsProvider.hasDownloadServer,
          ),
        ),
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider.value(value: settingsProvider),
        ChangeNotifierProvider.value(value: musicProvider),
        ChangeNotifierProvider.value(value: downloadProvider),
        ChangeNotifierProvider.value(value: heardyMixerProvider),
        ChangeNotifierProvider.value(value: playlistTransitionsProvider),
        ChangeNotifierProvider.value(value: syncProvider),
        ChangeNotifierProvider.value(value: folderSyncProvider),
        ChangeNotifierProvider.value(value: lanSyncProvider),
        ChangeNotifierProvider.value(value: notificationsProvider),
        ChangeNotifierProvider.value(value: updateGateProvider),
        ChangeNotifierProvider.value(value: guideController),
        ChangeNotifierProvider.value(value: skinProvider),
        ChangeNotifierProvider.value(value: audioEffectsService),
        ChangeNotifierProvider.value(value: followedArtistsProvider),
        ChangeNotifierProvider(
          create: (_) => ExploreProvider(
            source: downloadSource,
            country: () => settingsProvider.exploreCountry ?? deviceExploreCountry(),
            hiddenShelves: () => settingsProvider.exploreHiddenShelves,
            followedArtists: () => followedArtistsProvider.followed,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => CloudLibraryProvider(
            cloud: cloudSource,
            downloads: downloadProvider,
            source: downloadSource,
          ),
        ),
      ],
      child: const HeardyApp(),
    ),
  );

  // Restaurar estado de reproducción una vez que el primer frame ya se dibujó —
  // condición real (el widget tree y sus Providers ya existen), no un delay
  // arbitrario adivinado. `restorePlaybackState` es idempotente por estado
  // real (ver MusicProvider), así que no depende de correr en un momento exacto.
  musicProvider.playingSongIdReader = () => audioHandler.mediaItem.value?.id;
  Future<void> startSession() async {
    if (Platform.isAndroid) {
      // Nunca antes de `runApp` con await: sin Activity el motor descarta esta
      // llamada sin responder y la app se quedaba para siempre en el icono.
      unawaited(SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]));
      unawaited(_requestNotificationPermission());
    }
    // Una sola vez, antes de restaurar: así la cola restaurada ya lee las uris
    // nuevas de las canciones que el ordenamiento mueva a su carpeta.
    await musicProvider.runInitialLibraryTidy();
    musicProvider.restorePlaybackState(audioHandler);
    // Audio que otra app abrió o compartió con Heardy (solo Android). Después
    // del ordenamiento inicial, para no escribir en la biblioteca a la vez.
    incomingAudioService.start((items) => showIncomingAudioOnNavigator(desktopRootNavigatorKey, items));
    unawaited(incomingAudioService.pump());
    // Retoma una tanda que quedó a medias porque el proceso murió. La cola
    // vive en SQLite justamente para esto; si está vacía, processQueue sale
    // enseguida sin hacer nada.
    downloadProvider.processQueue();
    // Lo que quedó en la lista de espera por falta de conexión se resuelve
    // en cada arranque en frío.
    downloadProvider.retryPendingImports();
    // La sincronización con la nube es solo manual (Ajustes > Sincronizar ahora).
    // Igual que syncNow(): nunca await'ado, y sin sesión simplemente no
    // encuentra solicitudes de amistad (ver NotificationsProvider). Es también
    // la primera comprobación de versión de la puerta de actualización.
    notificationsProvider.refresh();
  }

  WidgetsBinding.instance.addPostFrameCallback((_) {
    // En escritorio la ventana puede empezar oculta en la bandeja: ahí no se
    // espera a que esté visible.
    if (Platform.isAndroid) {
      // Con una ventana, a estas alturas el sistema ya avisó de algún estado.
      ExitDiagnostics.startedWithoutWindow = WidgetsBinding.instance.lifecycleState == null;
      RunOnceOnResume(startSession).attach(WidgetsBinding.instance);
    } else {
      startSession();
    }
  });
}

class HeardyApp extends StatelessWidget {
  const HeardyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<SettingsProvider, SkinProvider>(
      builder: (context, settings, skins, _) {
        AppTheme.applyPreset(settings.preset);
        AppTheme.applyCustomColors(
          primary: settings.customPrimary,
          secondary: settings.customSecondary,
          combined: settings.customCombined,
        );
        return MaterialApp(
          navigatorKey: desktopRootNavigatorKey,
          title: 'Heardy',
          debugShowCheckedModeBanner: false,
          theme: skinThemeData(skins, originalFont: settings.appFont.family),
          locale: settings.locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          initialRoute: '/',
          onGenerateRoute: RouteGenerator.generateRoute,
          builder: (context, child) => child == null
              ? const SizedBox.shrink()
              : SkinRepaint(child: _DesktopPlaybackShortcuts(
                  // Por dentro del marco: la barra de título tiene alto fijo y
                  // no es contenido de la app.
                  // El telón cubre también la barra de título, que cambia de color.
                  child: SkinTransition(
                    child: _DesktopWindowChrome(
                      // Por encima del Navigator: cubre diálogos y rutas empujadas.
                      child: UpdateGate(
                        child: UserTextScale(scale: settings.textScale, child: GuideOverlay(child: child)),
                      ),
                    ),
                  ),
                )),
        );
      },
    );
  }
}

class RouteGenerator {
  static Route<dynamic> generateRoute(RouteSettings settings) {
    final args = settings.arguments;

    switch (settings.name) {
      case '/':
        return MaterialPageRoute(builder: (_) => const LegalGate(child: MainShellScreen()));
      case '/playlist':
        if (args is String) {
          return MaterialPageRoute(
            builder: (_) => PlaylistPage(playlistId: args),
          );
        }
        return _errorRoute('ID de lista inválido');
      default:
        return _errorRoute('Ruta no encontrada');
    }
  }

  static Route<dynamic> _errorRoute(String message) {
    return MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Error')),
        body: Center(
          child: Text(
            message,
            style: const TextStyle(fontSize: 16, color: Colors.redAccent),
          ),
        ),
      ),
    );
  }
}

/// Atajos de teclado de escritorio (W3 del plan de escritorio): espacio =
/// pausa/reproduce, flechas izquierda/derecha = retroceder/adelantar 10s,
/// flechas arriba/abajo = volumen. Sólo si no hay un
/// campo de texto con foco — si no, escribir un espacio en el buscador o al
/// renombrar una playlist activaría play/pause en vez de escribir.
/// `desktopShortcutFor` (services/desktop_shortcuts.dart) es la única parte
/// realmente probada; esto es sólo el cableado.
class _DesktopPlaybackShortcuts extends StatelessWidget {
  final Widget child;
  const _DesktopPlaybackShortcuts({required this.child});

  @override
  Widget build(BuildContext context) {
    if (!_isDesktop) return child;
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final focusedContext = FocusManager.instance.primaryFocus?.context;
        if (focusedContext != null && focusedContext.findAncestorWidgetOfExactType<EditableText>() != null) {
          return KeyEventResult.ignored;
        }
        final audioHandler = Provider.of<AudioPlayerHandler>(context, listen: false);
        switch (desktopShortcutFor(event.logicalKey)) {
          case DesktopPlaybackShortcut.playPause:
            audioHandler.playbackState.value.playing ? audioHandler.pause() : audioHandler.play();
            return KeyEventResult.handled;
          case DesktopPlaybackShortcut.seekBack:
            audioHandler.seekRelative(const Duration(seconds: -10));
            return KeyEventResult.handled;
          case DesktopPlaybackShortcut.seekForward:
            audioHandler.seekRelative(const Duration(seconds: 10));
            return KeyEventResult.handled;
          case DesktopPlaybackShortcut.volumeUp:
            audioHandler.setVolume(steppedVolume(audioHandler.volume.value, up: true));
            return KeyEventResult.handled;
          case DesktopPlaybackShortcut.volumeDown:
            audioHandler.setVolume(steppedVolume(audioHandler.volume.value, up: false));
            return KeyEventResult.handled;
          case DesktopPlaybackShortcut.mediaPlayPause:
          case DesktopPlaybackShortcut.next:
          case DesktopPlaybackShortcut.previous:
            if (!shouldHandleMediaKeyInApp(taskbarService?.nativeHotkeysActive ?? false)) {
              return KeyEventResult.ignored;
            }
            final s = desktopShortcutFor(event.logicalKey);
            if (s == DesktopPlaybackShortcut.next) {
              audioHandler.skipToNext();
            } else if (s == DesktopPlaybackShortcut.previous) {
              audioHandler.skipToPrevious();
            } else {
              audioHandler.playbackState.value.playing ? audioHandler.pause() : audioHandler.play();
            }
            return KeyEventResult.handled;
          case DesktopPlaybackShortcut.none:
            return KeyEventResult.ignored;
        }
      },
      child: child,
    );
  }
}

/// En escritorio, la barra de título propia va por encima de TODO el
/// `Navigator` raíz: así también queda arriba en las pantallas que se abren
/// a pantalla completa fuera del shell (login, ajustes, restaurar desde la
/// cuenta, perfil de un amigo…), que si no dejarían la ventana sin forma de
/// moverse o cerrarse. El `MediaQuery` se recorta a la altura que de verdad
/// queda debajo, para que nada calcule con los 40 px que ya no tiene. En
/// Android devuelve el hijo tal cual.
class _DesktopWindowChrome extends StatelessWidget {
  final Widget child;
  const _DesktopWindowChrome({required this.child});

  @override
  Widget build(BuildContext context) {
    if (!_isDesktop) return child;
    final mq = MediaQuery.of(context);
    final height = (mq.size.height - desktopTitleBarHeight).clamp(0.0, double.infinity);
    return Column(
      children: [
        SkinSlot(
          skinned: (context, skin) => skin.desktopTitleBar(context),
          original: (_) => const DesktopTitleBar(),
        ),
        Expanded(
          child: MediaQuery(
            data: mq.copyWith(size: Size(mq.size.width, height)),
            child: child,
          ),
        ),
      ],
    );
  }
}
