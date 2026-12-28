# Temas (skins)

Un tema cambia el aspecto de casi toda la app y nada más: la reproducción, las descargas, la base de datos y la
sincronización no saben cuál está puesto. Se cambia al momento en Ajustes > Temas.

## Regla principal

**Todo es opcional.** `HeardySkin` devuelve `null` en lo que no sobrescribe y eso lo dibuja el diseño original con la
paleta y las letras del tema. Se puede avanzar pantalla a pantalla con la app siempre usable. Las pantallas poco
usadas (Mixer, transiciones, ecualizador, amigos, historial, ajustes…) se quedan así a propósito.

## Qué archivos toca cada tema

Sólo estos, para que cinco temas avancen en paralelo sin pisarse:

| Dónde | Qué |
|---|---|
| `lib/skins/<id>/**` | Todo el código. `<id>_skin.dart` es la entrada; `<id>_strings.dart`, los textos |
| `assets/skins/<id>/` | Imágenes, tipografías, licencias y `preview.png` |
| `pubspec.yaml` | Sólo el hueco `# --- skin: <id> ---` de `fonts:` |
| `test/skins/<id>/**` | Sus pruebas |

El registro, los enum, los arb y las pantallas compartidas no se tocan. Si falta algo en el contrato, se avisa en vez
de editarlo por libre.

## Entrada: `HeardySkin`

| Miembro | Uso |
|---|---|
| `palette(options)` | `SkinPalette`: de aquí salen `AppTheme`, `AppColors` y el `ThemeData` |
| `typography(options)` | Familias `display` (títulos) y `body` (todo lo demás) |
| `theme(base, options)` | Retoque final del `ThemeData` (formas, transiciones) |
| `navPages` | Secciones de su navegación; la primera es la de inicio. Vacía = barra original |
| `mobileShell(context, shell, content)` | Armazón del móvil, con su `Scaffold`, fondo y `SafeArea` |
| `desktopShell(context, shell, content)` | Armazón de escritorio completo; o las piezas `desktopSidebar`, `desktopPlaybackBar`, `desktopNowPlayingPanel` |
| `desktopTitleBar(context)` | Barra de título; alto fijo `desktopTitleBarHeight` (40). Va fuera del `Navigator` |
| `page(context, page, active:)` | Contenido de una sección. Sin `Scaffold`: el fondo es del armazón |
| `playlist`, `onlinePlaylist`, `nowPlaying`, `search`, `statistics` | Rutas completas, con `Scaffold` propio |
| `miniPlayer(context)` | El de las rutas empujadas en el móvil |
| `optionsPanel(context)` | Controles de sus opciones, bajo las tarjetas de Temas |
| `guides` | Guías de Ajustes > Guías; la primera se ofrece al estrenar el tema |
| `registerLicenses()` | `registerAssetLicense('Fuente (OFL)', 'assets/skins/<id>/OFL-x.txt')` |

Los builders reciben un `context` vivo: se puede usar `context.watch` dentro. Mejor devolver un widget propio y leer
el estado en su `build`.

## Navegación: `SkinShell`

`SkinShellScope.of(context)` dentro del armazón (o el parámetro `shell`):

- `page`, `selectPage(SkinPage.x)`, `badgeOf(page)` (bandeja, descargas).
- `openPlaylist(id)`, `push(route)`: en el móvil encima de todo; en el escritorio dentro de `content`.
- `openNowPlaying()`: la sección `nowPlaying` si está en `navPages`; si no, el panel (escritorio) o la ruta (móvil).
- `panelOpen`, `setPanelOpen(bool)`: lo abre también la app al pulsar play en el escritorio. Un `desktopShell` propio
  decide qué hace con él.
- `openStatistics()`, `isDesktop`.

Las cinco secciones de siempre (`home`, `inbox`, `add`, `explore`, `settings`) están siempre montadas y se pueden abrir
con `selectPage` aunque no estén en `navPages`: **el tema tiene que dejar llegar a todas, sobre todo a Ajustes**, o no
habría forma de salir de él. `nowPlaying`, `statistics` y `library` sólo existen si están en `navPages`.

`content` lleva una `GlobalKey`: tiene que aparecer **exactamente una vez** y siempre (nunca condicionado). En el
escritorio es un `Navigator`.

En una ruta empujada sobre el `Navigator` raíz (móvil) no hay armazón: usar `SkinShellScope.maybeOf`.

Cortes: `isDesktopLayout(width)` es `width >= 900` (`desktop_layout.dart`); la ventana mínima es 1040×640. En Windows
hay ventana estrecha: el móvil también se ve allí.

## Colores y letras

- Compartidos: `AppColors.onSurface`, `AppColors.ink(alpha)`, `divider`, `sheet`, `onPrimary`, `danger`, `warning`,
  `success`, `AppTheme.primary`, `primaryLight` (acento como texto), `surface`, `glassCard()`, `gradientScaffold()`,
  `AppTheme.displayFont`.
- Encima de una carátula o de un degradado de carátula, blanco fijo.
- **Son estáticos y cambian en caliente: ningún widget con ellos puede guardarse en un `static`, un `final` de nivel
  superior ni un `const` con el color dentro.** `SkinRepaint` redibuja todo al cambiar.
- `primaryLight` necesita contraste sobre `surface` y el fondo; hay una prueba de contraste para todos los temas.
- Los colores por zona, los preajustes y la tipografía elegida por el usuario sólo valen en el original. El tamaño del
  texto vale siempre: nada de alturas fijas alrededor de un texto.

## Opciones

`context.watch<SkinProvider>().options` da un `SkinOptions`:

```dart
final wall = options.choice('wall', CantoWall.values, or: CantoWall.bruma);
context.read<SkinProvider>().setOption('wall', CantoWall.noche); // null = predeterminado
```

También `flag`, `number`, `integer`, `text`, `texts` y `object`. Un valor dañado da el predeterminado. Cada tema tiene
las suyas y «Restablecer» las borra. `setOption` avisa a toda la app: en un deslizador, guardar en `onChangeEnd`.

## Textos

`SkinText('español', 'English')` en `<id>_strings.dart`; `.of(context, {'n': 3})` sustituye `{n}`. Lo que ya existe en
los arb se usa de `AppLocalizations`.

## Tipografías y recursos

1. Archivos y licencia en `assets/skins/<id>/` (ya declarada; las subcarpetas no, habría que evitarlas).
2. Familia con el nombre del tema delante en el hueco de `pubspec.yaml`: `Sumi Chonburi`. Dos temas pueden usar la
   misma fuente sin chocar.
3. `registerLicenses()`.
4. Sólo los pesos que se usan. Imágenes a su tamaño real y con `cacheWidth`: la app se instala entera.

`preview.png`: 3:4, unos 600×800. Sin ella se dibuja un esquema con la paleta.

## Lógica lista para usar

Mixins sobre `State` en `lib/screens/logic/`; las pantallas originales usan los mismos y son el ejemplo.

| Pantalla | Mixin | Da |
|---|---|---|
| Añadir | `ImportFlowMixin` | `urlController`, `pasteFromClipboard`, `analyzeUrl`, `isAnalyzing`, `matchProgress`, `errorMessage`, `errorIsOffline` + `saveForLater`, `analyzedTrack/Playlist/Spotify`, `downloadTrack/Playlist/SpotifyMatches`, `reviewSpotifyMatch` |
| Bandeja | `InboxFlowMixin` | `visibleInboxSongs`, `selectedIds`, `toggleSelectAll`, `assignSelected`, `ignoreSelected`, `restoreSelected`, `showIgnoredTab`, `scanLibrary`, `pickLibraryFolder`, `importAudioFile` |
| Explorar | `RemoteTrackActionsMixin`, `WidgetsBindingObserver`, `ExploreFlowMixin` (en ese orden) | `watchExplore()` en `build`, `playExploreTrack`, `openArtistByName`, `openRemoteAlbum`, `openRemotePlaylist`, `openMood`, `refreshExplore`; `buildShelf(id, gate)` da la estantería compartida |
| Búsqueda | `RemoteTrackActionsMixin`, `SearchFlowMixin` | `syncLibrary()` en `build`, `onSearchChanged`, `localMatches()`, `playLocalResult(song, results)` (la cola son todos los resultados), `switchSearchScope`, `youtubeResults` |
| Playlist | `PlaylistDetailMixin` | canciones en `MusicProvider.currentPlaylistSongs`; `orderedSongs`, `playSong`, `playNext`, `removeSongWithUndo`, `reorderVisible`, `showSongActions`, `updateFromYoutube`, `runRematch` |
| Reproductor | `NowPlayingMixin` | `trackCover(item)` en `build` y `dominantColor`, `showPlayerOptions`, `showLyricsSheet`, `showQueueSheet`, `openArtist`, `addCurrentToPlaylist` |
| Letra | `LyricsMixin` | `lyricLines`, `activeLine`, `wordPosition`, `lyricsLoading`, `toggleTranslation`, `lyricsScroll`, `lyricKeys`, `mixSources` |

Otros:

- Playlists: `DatabaseHelper.instance.getPlaylistSummary(id)` y `lib/widgets/playlist_actions.dart`
  (`playWholePlaylist`, `createPlaylistFlow`, `showRenamePlaylist`, `confirmDeletePlaylist`, `openFriends`).
- Estado de lo que suena: `AudioPlayerHandler` (`mediaItem`, `playbackState`, `queue`, `player.positionStream`, `seek`,
  `skipToNext`, `volume`, `overlapView` durante una transición).
- Onda: `WaveformPeaks(mediaItem:, builder: (context, peaks) => …)`; `peaks` es null hasta que se calcula. `SeekBar` y
  `WaveformSeekSection` son los originales.
- Carátulas: `SmartAlbumArt`, `PlaylistCover`. Cola y letra ya hechas para incrustar: `QueueBottomSheet(embedded: true)`,
  `LyricsBottomSheet(embedded: true)`.
- Descargas en curso, en espera y fallidas: `DownloadProvider`.
- Estadísticas: `PeriodStatisticsController` (`load`, `setPeriod`, `previous`, `next`, `canGoNext`, `data`, `selectBar`) y
  los textos de `statistics_labels.dart`. `ListeningToday(builder:)` da los segundos de hoy. Los cálculos no se repiten.

En el escritorio, los botones que lanzan música ya abren el panel a través de `DesktopShellScope`; `playSong`,
`playWholePlaylist` y compañía lo hacen solos.

## Guías

Una guía propia es un `SkinGuide(key: 'canto_tour', title:, description:, steps:)`; la clave es estable y única. Los
textos salen de `SkinText`: `copy: CantoStrings.guideShelf.guide`, `title: (l) => CantoStrings.tour.resolve(l.localeName)`.

- `GuideStep.target` es un `GuideTargetId`. Para controles propios, `skin1` … `skin8` con un alias con nombre en
  `<id>_guides.dart`. Se envuelve el control real con `GuideTarget(id, child:)`.
- `tab` o `place` (`nowPlaying`, `statistics`, `library`, `search`…) dicen adónde ir antes.
- Si un objetivo no aparece, la tarjeta sale sin hueco: nunca bloquea.
- Para ofrecer también las de siempre: `[propia, ...super.guides]`. Sus pasos necesitan los objetivos siguientes en las
  pantallas que el tema redibuje:

| Pantalla | `GuideTargetId` que conservar |
|---|---|
| Armazón | `navigation` |
| Inicio | `newPlaylist`, `playlistList`, `friends`, `smartLists` |
| Bandeja | `chooseFolder`, `inboxRescan`, `inboxImport`, `inboxOtherDevices` |
| Añadir | `linkField`, `analyzeLink`, `addLinkToPlaylist` |
| Explorar | `exploreSearch`, `mixerButton`, `mixesEntry` |
| Búsqueda | `searchScope` |
| Playlist | `transitionsSwitch` (en `PlaylistTransitionsEntry`) |
| Reproductor | `lyrics` |
| Estadísticas | `statistics` |

## Pruebas

`test/support/skin_harness.dart` monta la app con dobles y una base de datos real en una carpeta temporal:

```dart
await tester.runAsync(() async {          // todo dentro
  await loadHarnessFonts();
  final h = await SkinHarness.create(prefs: {SkinProvider.skinKey: 'canto'});
  await setHarnessSize(tester, kPhoneSmall); // kPhone, kDesktop
  await tester.pumpWidget(h.host(const MainShellScreen()));
  await pumpFrames(tester);                // nunca pumpAndSettle
  …
  await tester.pumpWidget(const SizedBox());
  await h.dispose();
});
```

`h.handler.calls` guarda las órdenes al reproductor, `h.textScale.value` cambia el tamaño de letra, `songCount: 0` y
`folder: false` dan los estados vacíos y `capturePng` una captura. `FLUTTER_ROOT` tiene que estar definida para ver texto
de verdad; las tipografías de `pubspec.yaml` se cargan solas. Con `body` en null, los títulos de las barras salen como
cuadros: es de las pruebas, no de la app.

- `flutter test test/skins/skins_screens_test.dart --name "canto:"` recorre el tema entero a 360×780, 390×844 y 1280×800,
  y con la letra al 130 %. Con `HEARDY_SHOTS=C:/ruta` guarda un PNG de cada parada.
- `test/support/probe_skin.dart` es un tema claro mínimo que sirve de ejemplo.
- `test/skins/original_look_test.dart` compara el original contra capturas de referencia.

## Lista final

- [ ] Se llega a Ajustes, Bandeja, Añadir, Explorar, Estadísticas y a la letra y la cola, en móvil y en escritorio.
- [ ] Sin carpeta elegida, sin canciones, sin nada sonando y sin sesión, cada pantalla dice qué hacer.
- [ ] Títulos larguísimos, letra al 130 %, 360 px de ancho y ventana de 1040×640 sin desbordes.
- [ ] Cada opción se ve al momento y sobrevive a un reinicio; variantes claras y oscuras legibles.
- [ ] Botones con `tooltip` o `Semantics`; zonas táctiles de 44 px; animaciones quietas con `MediaQuery.disableAnimationsOf`.
- [ ] Textos en español e inglés; licencias registradas; `preview.png`.
- [ ] Guía propia recorrida entera en móvil y escritorio.
- [ ] `dart analyze lib test` y las pruebas de `test/skins/` limpias.
