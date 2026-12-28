import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/explore.dart';
import '../../models/followed_artist.dart';
import '../../models/song.dart';
import '../../providers/auth_provider.dart';
import '../../providers/explore_provider.dart';
import '../../providers/followed_artists_provider.dart';
import '../../providers/music_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/audio_player_handler.dart';
import '../../services/download_source.dart';
import '../../services/explore_queue.dart';
import '../../services/explore_logic.dart';
import '../../services/remote_track_actions.dart';
import '../../services/stream_resolver.dart';
import '../../widgets/desktop_shell_scope.dart';
import '../../widgets/explore_customize_sheet.dart';
import '../../widgets/explore_shelves.dart';
import '../../widgets/remote_track_actions_mixin.dart';
import '../../widgets/remote_track_tile.dart';
import '../../widgets/skeleton_box.dart';
import '../auth/login_screen.dart';
import '../explore_artist_screen.dart';
import '../explore_collection_screen.dart';
import '../explore_mood_screen.dart';
import '../search_screen.dart';
import '../../theme/app_colors.dart';

/// Explorar sin su aspecto: cuándo se carga, reproducir, abrir artistas,
/// álbumes, listas y ambientes, y las preferencias. [buildShelf] da cada
/// estantería con el dibujo compartido, para el tema que no haga la suya.
mixin ExploreFlowMixin<W extends StatefulWidget> on State<W>, RemoteTrackActionsMixin<W>, WidgetsBindingObserver {
  /// Es la sección visible: hasta entonces no se pide nada a la red.
  bool get exploreActive;

  bool _networkRequested = false;
  bool _wasActive = false;
  bool _startingPlay = false;
  String? resolvingArtist;
  late int _followedRevision;

  @override
  void initState() {
    super.initState();
    _wasActive = exploreActive;
    _followedRevision = context.read<FollowedArtistsProvider>().revision;
    initRemoteTrackActions();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => onActivated());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Volver a la app tras horas: sin esto Explorar seguía mostrando lo mismo
    // hasta matar el proceso. El estrangulado (15 min) vive en el provider.
    if (state == AppLifecycleState.resumed) onActivated();
  }

  @override
  void didUpdateWidget(covariant W oldWidget) {
    super.didUpdateWidget(oldWidget);
    final opened = exploreActive && !_wasActive;
    _wasActive = exploreActive;
    if (opened) onActivated();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    disposeRemoteTrackActions();
    super.dispose();
  }

  @override
  Iterable<RemoteTrack> get streamErrorLookupTracks sync* {
    final provider = context.read<ExploreProvider>();
    yield* provider.radio.data ?? const [];
    for (final shelf in provider.home.data ?? const <ExploreShelf>[]) {
      yield* shelf.tracks;
    }
  }

  RemoteAccessGate exploreGate() => remoteAccessGate(
        hasServer: context.read<SettingsProvider>().hasDownloadServer,
        isSignedIn: context.read<HeardyAuthProvider>().isReady,
        loginRequired: context.read<ExploreProvider>().loginRequired,
      );

  void onActivated() {
    if (!mounted || !exploreActive) return;
    final provider = context.read<ExploreProvider>();
    // El historial cambia al escuchar; se relee cada vez que se abre la pestaña.
    if (exploreGate() == RemoteAccessGate.ok) {
      _networkRequested = true;
      provider.refreshIfStale();
    } else {
      provider.loadLocal();
    }
  }

  Future<void> refreshExplore() async {
    final provider = context.read<ExploreProvider>();
    // Pedido a mano se reintenta aunque el servidor exigiera sesión: pudo
    // actualizarse desde entonces.
    if (exploreGate() == RemoteAccessGate.noServer) return provider.loadLocal();
    await provider.refresh();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(provider.hasNetworkError ? l10n.exploreRefreshFailed : l10n.exploreRefreshed),
      ));
  }

  Future<void> playLocalSong(Song song, List<Song> list) async {
    DesktopShellScope.maybeOf(context)?.openNowPlaying();
    final handler = context.read<AudioPlayerHandler>();
    final label = AppLocalizations.of(context)!.exploreRecentTitle;
    await context.read<MusicProvider>().playSearchResults(list, song, handler, label);
  }

  /// Acción por defecto de una tarjeta: reproducir. Si la canción ya está en la
  /// biblioteca se usa el archivo local (sin red); si no, streaming.
  Future<void> playExploreTrack(RemoteTrack track, {List<RemoteTrack>? queue}) async {
    if (_startingPlay || streamingTrackId != null) return;
    _startingPlay = true;
    try {
      final local = await context.read<ExploreProvider>().findLocalSong(track.id);
      if (!mounted) return;
      if (local != null) {
        await playLocalSong(local, [local]);
        return;
      }
      if (queue != null && queue.isNotEmpty) {
        await listenRemoteQueue(queue, track);
      } else {
        await listenRemoteTrack(track);
      }
    } finally {
      _startingPlay = false;
    }
  }

  /// Tras un cambio de ajustes (secciones o país) el provider carga lo recién
  /// mostrado y recarga las regionales; sin acceso remoto sólo las locales.
  void applyPreferences() {
    if (!mounted) return;
    final provider = context.read<ExploreProvider>();
    if (exploreGate() == RemoteAccessGate.ok) {
      provider.syncPreferences();
    } else {
      provider.loadLocal();
    }
  }

  void openCustomize() => showExploreCustomizeSheet(context, onChanged: applyPreferences);

  Future<void> hideShelf(ExploreShelfId id) => context.read<SettingsProvider>().setExploreShelfHidden(id, true);

  Future<void> restoreShelves() async {
    await context.read<SettingsProvider>().showAllExploreShelves();
    applyPreferences();
  }

  Widget sectionMenu(ExploreShelfId id) {
    final l10n = AppLocalizations.of(context)!;
    return PopupMenuButton<String>(
      key: Key('explore_section_menu_${id.name}'),
      tooltip: l10n.exploreSectionMenuTooltip,
      icon: Icon(Icons.more_horiz_rounded, color: AppColors.ink(0.6)),
      onSelected: (action) {
        if (action == 'hide') {
          hideShelf(id);
        } else {
          showExploreCountryPicker(context, onChanged: applyPreferences);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'hide', child: Text(l10n.exploreSectionHide)),
        if (isRegionalShelf(id)) PopupMenuItem(value: 'country', child: Text(l10n.exploreSectionChangeCountry)),
      ],
    );
  }

  void openExploreSearch([String? query]) =>
      Navigator.of(context).push(SearchScreen.route(initialQuery: query));

  void openLogin() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen()));

  /// "Tus artistas" sólo guarda el nombre: se busca el canal y se abre el
  /// perfil; sin resultado (o con error) se cae a la búsqueda de siempre.
  Future<void> openArtistByName(String name) async {
    if (resolvingArtist != null) return;
    final source = context.read<DownloadSource>();
    final navigator = Navigator.of(context);
    final gate = exploreGate();
    if (gate != RemoteAccessGate.ok) {
      openExploreSearch(name);
      return;
    }
    setState(() => resolvingArtist = name);
    ExploreArtistHit? hit;
    try {
      hit = pickArtistHit(await source.exploreArtistSearch(name));
    } catch (_) {
      hit = null;
    } finally {
      if (mounted) setState(() => resolvingArtist = null);
    }
    if (!mounted) return;
    if (hit == null) {
      navigator.push(SearchScreen.route(initialQuery: name));
      return;
    }
    final chosen = hit;
    navigator.push(ExploreArtistScreen.route(
      name: chosen.name,
      channelId: chosen.channelId,
      thumbnailUrl: chosen.thumbnailUrl,
      loader: () => source.exploreArtist(chosen.channelId),
    ));
  }

  void openFollowed(ExploreRelatedArtist artist) {
    final source = context.read<DownloadSource>();
    Navigator.of(context).push(ExploreArtistScreen.route(
      name: artist.name,
      channelId: artist.channelId,
      thumbnailUrl: artist.thumbnailUrl,
      loader: () => source.exploreArtist(artist.channelId),
    ));
  }

  void openRemotePlaylist(ExplorePlaylist p) {
    final source = context.read<DownloadSource>();
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ExploreCollectionScreen(
        title: p.title,
        thumbnailUrl: p.thumbnailUrl,
        loader: () => source.explorePlaylist(p.playlistId),
      ),
    ));
  }

  void openRemoteAlbum(ExploreAlbum a) {
    final source = context.read<DownloadSource>();
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ExploreCollectionScreen(
        title: a.title,
        subtitle: a.artist,
        thumbnailUrl: a.thumbnailUrl,
        loader: () => source.exploreAlbum(a.browseId),
      ),
    ));
  }

  void openMood(ExploreMood mood) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExploreMoodScreen(mood: mood)));

  /// Se llama en `build`: escucha lo que hace falta, dispara la carga cuando
  /// toca y dice qué estanterías mostrar.
  ({RemoteAccessGate gate, List<ExploreShelfId> shelves, bool allHidden}) watchExplore() {
    final provider = context.watch<ExploreProvider>();
    final followed = context.watch<FollowedArtistsProvider>();
    final settings = context.watch<SettingsProvider>();
    final gate = remoteAccessGate(
      hasServer: settings.hasDownloadServer,
      isSignedIn: context.watch<HeardyAuthProvider>().isReady,
      loginRequired: provider.loginRequired,
    );
    // Iniciar sesión (o configurar el servidor) con la pestaña ya abierta
    // dispara la carga de red sin esperar a volver a entrar. Por [onActivated]
    // y no `loadNetwork`, que dejaría en error las que fallaron sin sesión.
    if (gate == RemoteAccessGate.ok) {
      if (exploreActive && !_networkRequested) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_networkRequested) onActivated();
        });
      }
      // Seguir o dejar de seguir (también desde un perfil abierto encima)
      // actualiza las novedades; con la pestaña oculta espera a que se abra.
      if (exploreActive && followed.revision != _followedRevision) {
        _followedRevision = followed.revision;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) context.read<ExploreProvider>().syncFollowedReleases();
        });
      }
    } else {
      _networkRequested = false;
    }
    final hidden = settings.exploreHiddenShelves;
    return (
      gate: gate,
      shelves: exploreShelvesToShow(
        order: settings.exploreShelfOrder,
        hidden: hidden,
        online: gate == RemoteAccessGate.ok,
      ),
      allHidden: hidden.length >= ExploreShelfId.values.length,
    );
  }

  Widget buildAllHidden(AppLocalizations l10n) {
    return ExploreHintCard(
      title: l10n.exploreAllHiddenTitle,
      body: l10n.exploreAllHiddenBody,
      actionLabel: l10n.exploreRestoreSections,
      onAction: restoreShelves,
      actionKey: const Key('explore_restore_button'),
    );
  }

  Widget buildRecent(AppLocalizations l10n, ExploreProvider provider) {
    return ExploreShelfFrame<List<Song>>(
      title: l10n.exploreRecentTitle,
      trailing: sectionMenu(ExploreShelfId.recent),
      state: provider.recent,
      onRetry: provider.loadLocal,
      skeleton: const QuickPicksSkeleton(),
      isEmpty: (songs) => songs.isEmpty,
      emptyState: ExploreEmptyNote(l10n.exploreRecentEmpty),
      builder: (songs) => QuickPicksGrid(
        columns: chunkColumns(songs),
        onTap: (song) => playLocalSong(song, songs),
      ),
    );
  }

  Widget buildArtists(AppLocalizations l10n, ExploreProvider provider) {
    return ExploreShelfFrame<List<String>>(
      title: l10n.exploreArtistsTitle,
      trailing: sectionMenu(ExploreShelfId.artists),
      state: provider.artists,
      onRetry: provider.loadLocal,
      skeleton: const ExploreCardsSkeleton(size: ArtistAvatarsRow.size, circle: true),
      isEmpty: (artists) => artists.isEmpty,
      builder: (artists) => ArtistAvatarsRow(artists: artists, onTap: openArtistByName, loadingArtist: resolvingArtist),
    );
  }

  /// Local: seguir artistas no necesita cuenta (sincronizarlos por la nube, sí).
  Widget buildFollowed(AppLocalizations l10n, FollowedArtistsProvider followed) {
    return ExploreShelfFrame<List<FollowedArtist>>(
      title: l10n.exploreFollowedTitle,
      trailing: sectionMenu(ExploreShelfId.followed),
      state: followed.isLoaded ? ShelfState.data(followed.followed) : const ShelfState.idle(),
      onRetry: followed.load,
      skeleton: const ExploreCardsSkeleton(size: ExploreRelatedArtistsRow.size, circle: true),
      isEmpty: (artists) => artists.isEmpty,
      emptyState: ExploreEmptyNote(l10n.exploreFollowedEmpty),
      builder: (artists) => ExploreRelatedArtistsRow(
        artists: [
          for (final a in artists)
            ExploreRelatedArtist(channelId: a.channelId, name: a.name, thumbnailUrl: a.thumbnailUrl),
        ],
        onTap: openFollowed,
      ),
    );
  }

  Widget? buildMoods(ExploreProvider provider) {
    final moods = flattenMoods(provider.moods.data ?? const []);
    if (moods.isEmpty) return null;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: MoodChipsRow(moods: moods, onTap: openMood),
    );
  }

  /// null si esta estantería no tiene nada que dibujar. Sin acceso remoto, la
  /// de red que llega aquí es el sitio del aviso (ver [exploreShelvesToShow]).
  Widget? buildShelf(ExploreShelfId id, RemoteAccessGate gate) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.read<ExploreProvider>();
    final followed = context.read<FollowedArtistsProvider>();
    if (gate != RemoteAccessGate.ok && kExploreNetworkShelves.contains(id)) {
      return ExploreHintCard(
        title: l10n.exploreOnlineHintTitle,
        body: gate == RemoteAccessGate.noServer ? l10n.exploreNeedsServerBody : l10n.exploreNeedsLoginBody,
        actionLabel: gate == RemoteAccessGate.needsLogin ? l10n.authRequiredButton : null,
        onAction: gate == RemoteAccessGate.needsLogin ? openLogin : null,
      );
    }
    return switch (id) {
      ExploreShelfId.moods => buildMoods(provider),
      ExploreShelfId.recent => buildRecent(l10n, provider),
      ExploreShelfId.followed => buildFollowed(l10n, followed),
      ExploreShelfId.artists => buildArtists(l10n, provider),
      ExploreShelfId.followedReleases when followed.followed.isEmpty => null,
      ExploreShelfId.followedReleases =>
        ExploreShelfFrame<List<ExploreAlbum>>(
          title: l10n.exploreFollowedReleasesTitle,
          trailing: sectionMenu(ExploreShelfId.followedReleases),
          state: provider.followedReleases,
          onRetry: () => provider.reloadShelf(ExploreShelfId.followedReleases),
          skeleton: const ExploreCardsSkeleton(),
          isEmpty: (l) => l.isEmpty,
          emptyState: ExploreEmptyNote(l10n.exploreFollowedReleasesEmpty),
          builder: (l) => ExploreAlbumsRow(albums: l, onTap: openRemoteAlbum),
        ),
      ExploreShelfId.radio =>
        ExploreShelfFrame<List<RemoteTrack>>(
          title: l10n.exploreRadioTitle,
          trailing: sectionMenu(ExploreShelfId.radio),
          state: provider.radio,
          onRetry: () => provider.reloadShelf(ExploreShelfId.radio),
          skeleton: const ExploreCardsSkeleton(size: RemoteTrackCard.size),
          isEmpty: (tracks) => tracks.isEmpty,
          builder: (tracks) => tracksRow(tracks),
        ),
      ExploreShelfId.charts =>
        ExploreShelfFrame<List<ExplorePlaylist>>(
          title: l10n.exploreChartsTitle,
          trailing: sectionMenu(ExploreShelfId.charts),
          state: provider.charts,
          onRetry: () => provider.reloadShelf(ExploreShelfId.charts),
          skeleton: const ExploreCardsSkeleton(size: 160),
          isEmpty: (l) => l.isEmpty,
          builder: (l) => ExplorePlaylistsRow(playlists: l, onTap: openRemotePlaylist),
        ),
      ExploreShelfId.newReleases =>
        ExploreShelfFrame<List<ExploreAlbum>>(
          title: l10n.exploreNewReleasesTitle,
          trailing: sectionMenu(ExploreShelfId.newReleases),
          state: provider.newReleases,
          onRetry: () => provider.reloadShelf(ExploreShelfId.newReleases),
          skeleton: const ExploreCardsSkeleton(),
          isEmpty: (l) => l.isEmpty,
          builder: (l) => ExploreAlbumsRow(albums: l, onTap: openRemoteAlbum),
        ),
      ExploreShelfId.home =>
        ExploreShelfFrame<List<ExploreShelf>>(
          title: null,
          state: provider.home,
          onRetry: () => provider.reloadShelf(ExploreShelfId.home),
          skeleton: const _HomeSkeleton(),
          isEmpty: (l) => l.isEmpty,
          builder: (shelves) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, shelf) in shelves.indexed) ...[
                ExploreShelfHeader(shelf.title, trailing: i == 0 ? sectionMenu(ExploreShelfId.home) : null),
                switch (shelf.kind) {
                  ExploreShelfKind.playlists =>
                    ExplorePlaylistsRow(playlists: shelf.playlists, onTap: openRemotePlaylist),
                  ExploreShelfKind.albums => ExploreAlbumsRow(albums: shelf.albums, onTap: openRemoteAlbum),
                  ExploreShelfKind.tracks => tracksRow(shelf.tracks, upscale: true),
                },
              ],
            ],
          ),
        ),
    };
  }

  Widget tracksRow(List<RemoteTrack> tracks, {bool upscale = false}) {
    return ExploreHorizontalList(
      height: exploreCardListHeight(context, RemoteTrackCard.size),
      itemCount: tracks.length,
      itemBuilder: (_, i) {
        final track = upscale ? withUpscaledThumbnail(tracks[i]) : tracks[i];
        return ExploreTrackCard(
          track: track,
          onDownload: () => downloadRemoteTrack(track),
          onPlay: streamingSupported
              ? () => playExploreTrack(
                    track,
                    queue: exploreQueueFrom(
                      tracks,
                      i,
                      transform: upscale ? withUpscaledThumbnail : null,
                    ),
                  )
              : null,
          isLoadingStream: streamingTrackId == track.id,
        );
      },
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(kExploreGutter, 28, kExploreGutter, 12),
          child: SkeletonBox(width: 170, height: 20),
        ),
        ExploreCardsSkeleton(size: RemoteTrackCard.size),
      ],
    );
  }
}
