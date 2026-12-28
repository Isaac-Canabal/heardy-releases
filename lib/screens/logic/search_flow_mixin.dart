import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/song.dart';
import '../../providers/auth_provider.dart';
import '../../providers/music_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/audio_player_handler.dart';
import '../../services/database_helper.dart';
import '../../services/download_source.dart';
import '../../services/explore_logic.dart';
import '../../models/explore.dart';
import '../../widgets/desktop_shell_scope.dart';
import '../../widgets/remote_track_actions_mixin.dart';
import '../../l10n/app_localizations.dart';
import '../search_screen.dart' show localSearchMatches;
import '../../services/friendly_error.dart';
import '../../services/input_sanitizer.dart';

/// Qué colección mira la búsqueda.
enum SearchScope { local, youtube }

/// La búsqueda sin su aspecto: en la biblioteca y en Internet, con su espera
/// al escribir. En `build` hay que llamar a [syncLibrary].
mixin SearchFlowMixin<W extends StatefulWidget> on State<W>, RemoteTrackActionsMixin<W> {
  /// Con valor, arranca en Internet con esa búsqueda ya lanzada.
  String? get initialSearchQuery => null;

  final searchController = TextEditingController();
  List<Song> librarySongs = [];
  String searchQuery = '';
  bool libraryLoading = true;
  // -1 so the very first build (version starts at 0 in MusicProvider)
  // triggers the initial load too — one mechanism for both "first open"
  // and "reload after a scan", instead of an initState that only ever
  // saw whatever existed at cold start (IndexedStack keeps this screen
  // alive, so initState never runs again).
  int _loadedVersion = -1;

  SearchScope searchScope = SearchScope.local;
  Timer? _debounce;
  SearchKind searchKind = SearchKind.songs;
  ExploreSearchResults exploreResults = const ExploreSearchResults();
  List<RemoteTrack> youtubeResults = [];
  bool youtubeLoading = false;
  String? youtubeError;
  // Descarta una respuesta que llega tarde de una búsqueda ya superada por
  // una más nueva — sin esto, escribir rápido puede hacer que el resultado
  // de la letra "b" pise al de "bon" si "b" tarda más en volver.
  int _searchGeneration = 0;
  @override
  void initState() {
    super.initState();
    initRemoteTrackActions();
    final initial = sanitizeSearchInput(initialSearchQuery ?? '');
    if (initial.isNotEmpty) {
      searchQuery = initial;
      searchController.text = initial;
      searchScope = SearchScope.youtube;
      scheduleYoutubeSearch();
    }
  }

  @override
  Iterable<RemoteTrack> get streamErrorLookupTracks => youtubeResults;

  @override
  void dispose() {
    disposeRemoteTrackActions();
    searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final songs = await DatabaseHelper.instance.getSongs();
    if (!mounted) return;
    setState(() {
      librarySongs = songs.where((s) => !s.missing).toList();
      libraryLoading = false;
    });
  }

  List<Song> localMatches() => localSearchMatches(librarySongs, searchQuery);

  Future<void> playLocalResult(Song song, List<Song> results) async {
    DesktopShellScope.maybeOf(context)?.openNowPlaying();
    final audioHandler = context.read<AudioPlayerHandler>();
    final albumLabel = AppLocalizations.of(context)!.searchResultsAlbumLabel;
    await context.read<MusicProvider>().playSearchResults(results, song, audioHandler, albumLabel);
  }

  void onSearchChanged(String value) {
    setState(() => searchQuery = sanitizeSearchInput(value));
    if (searchScope == SearchScope.youtube) scheduleYoutubeSearch();
  }

  void switchSearchScope(SearchScope scope) {
    setState(() => searchScope = scope);
    if (scope == SearchScope.youtube && searchQuery.isNotEmpty && youtubeResults.isEmpty && exploreResults.isEmpty) {
      scheduleYoutubeSearch();
    }
  }

  void switchSearchKind(SearchKind kind) {
    if (kind == searchKind) return;
    setState(() {
      searchKind = kind;
      youtubeResults = [];
      exploreResults = const ExploreSearchResults();
      youtubeError = null;
    });
    _debounce?.cancel();
    if (searchQuery.isNotEmpty) {
      runYoutubeSearch();
    } else {
      _searchGeneration++;
    }
  }

  void scheduleYoutubeSearch() {
    _debounce?.cancel();
    if (searchQuery.isEmpty) {
      setState(() {
        youtubeResults = [];
        exploreResults = const ExploreSearchResults();
        youtubeError = null;
        youtubeLoading = false;
      });
      return;
    }
    // Espera a que el usuario deje de escribir en vez de buscar en cada
    // pulsación — cada búsqueda es una petición real al servidor.
    _debounce = Timer(const Duration(milliseconds: 500), runYoutubeSearch);
  }

  Future<void> runYoutubeSearch() async {
    final query = searchQuery;
    final kind = searchKind;
    final generation = ++_searchGeneration;
    setState(() {
      youtubeLoading = true;
      youtubeError = null;
    });
    try {
      final source = context.read<DownloadSource>();
      final exploreKind = exploreKindFor(kind);
      if (exploreKind == null) {
        final maxResults = context.read<SettingsProvider>().maxSearchResults;
        final results = await source.search(query, limit: maxResults);
        if (!mounted || !isCurrentSearch(generation, _searchGeneration)) return;
        setState(() => youtubeResults = results);
      } else {
        final results = await source.exploreSearch(query, exploreKind, country: deviceExploreCountry());
        if (!mounted || !isCurrentSearch(generation, _searchGeneration)) return;
        setState(() => exploreResults = results);
      }
    } on DownloadSourceException catch (e) {
      if (!mounted || !isCurrentSearch(generation, _searchGeneration)) return;
      setState(() => youtubeError = localizedExploreError(
            AppLocalizations.of(context)!,
            e,
            signedIn: context.read<HeardyAuthProvider>().isReady,
          ));
    } catch (e) {
      if (!mounted || !isCurrentSearch(generation, _searchGeneration)) return;
      setState(() => youtubeError = AppLocalizations.of(context)!.searchFailedGeneric(localizedErrorReport(AppLocalizations.of(context)!, e)));
    } finally {
      if (mounted && isCurrentSearch(generation, _searchGeneration)) {
        setState(() => youtubeLoading = false);
      }
    }
  }

  /// Recarga las canciones cuando la biblioteca cambia.
  void syncLibrary() {
    final version = context.watch<MusicProvider>().librarySongsVersion;
    if (_loadedVersion == version) return;
    _loadedVersion = version;
    _load();
  }
}
