import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/download_provider.dart';
import '../../providers/music_provider.dart';
import '../../services/download_source.dart';
import '../../models/playlist.dart';
import '../../services/friendly_error.dart';
import '../../services/import_destination_logic.dart';
import '../../services/spotify_match.dart';
import '../../services/spotify_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/playlist_target_sheet.dart';
import '../../widgets/remote_track_actions_mixin.dart';
import '../../widgets/match_alternatives_sheet.dart';
import '../../l10n/app_localizations.dart';
import 'package:heardy/services/app_log.dart';
import '../../services/input_sanitizer.dart';
import '../../theme/app_colors.dart';

/// Qué resultó ser un enlace pegado, una vez analizado.
enum ImportUrlKind { video, playlist, spotify }

/// Todo lo que hace Añadir, sin cómo se ve: pegar, analizar, elegir destino y
/// encolar. El estado que cambia pasa por `setState`; la cola, la lista de
/// espera y los fallos se leen de `DownloadProvider`.
mixin ImportFlowMixin<W extends StatefulWidget> on State<W> {
  static final _spotify = SpotifyService();

  /// Sustituible en pruebas.
  SpotifyService get spotifyService => _spotify;

  final urlController = TextEditingController();
  bool isAnalyzing = false;
  ({int done, int total})? matchProgress;
  String? errorMessage;
  /// True sólo cuando [errorMessage] viene de
  /// [DownloadSourceErrorKind.network] — el único caso en el que tiene
  /// sentido ofrecer "guardar para más tarde" en vez de simplemente mostrar
  /// el error: los demás (401, 404, formato no soportado) no se arreglan
  /// solos con que el servidor vuelva a estar disponible.
  bool errorIsOffline = false;
  ImportUrlKind? analyzedKind;
  RemoteTrack? analyzedTrack;
  RemotePlaylist? analyzedPlaylist;
  SpotifyAnalysisResult? analyzedSpotify;
  List<SpotifyMatch>? analyzedSpotifyMatches;

  /// Respuesta a "¿solo esta canción o la playlist completa?" del último
  /// análisis; null si no hizo falta preguntar.
  bool? choseWholePlaylist;

  @override
  void dispose() {
    urlController.dispose();
    super.dispose();
  }

  void clearAnalysis() {
    analyzedKind = null;
    analyzedTrack = null;
    analyzedPlaylist = null;
    analyzedSpotify = null;
    analyzedSpotifyMatches = null;
    errorMessage = null;
    errorIsOffline = false;
  }

  bool looksLikePlaylist(String url) {
    final uri = Uri.tryParse(url);
    return uri?.queryParameters['list'] != null;
  }

  Future<bool?> askSongOrPlaylist() {
    final l10n = AppLocalizations.of(context)!;
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.importChoiceTitle,
                style: TextStyle(color: AppColors.onSurface, fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                key: const Key('import_choice_song'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: AppColors.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.music_note_rounded, size: 18),
                label: Text(l10n.importChoiceSongOnly),
                onPressed: () => Navigator.pop(sheetContext, false),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                key: const Key('import_choice_playlist'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.ink(0.08),
                  foregroundColor: AppColors.onSurface,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.queue_music_rounded, size: 18),
                label: Text(l10n.importChoicePlaylist),
                onPressed: () => Navigator.pop(sheetContext, true),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) return;
    urlController.text = text;
    urlController.selection = TextSelection.collapsed(offset: text.length);
  }

  Future<void> analyzeUrl() async {
    final url = sanitizeUrlInput(urlController.text);
    if (url.isEmpty) return;

    bool? wholePlaylist;
    if (needsSongOrPlaylistQuestion(url)) {
      wholePlaylist = await askSongOrPlaylist();
      if (wholePlaylist == null || !mounted) return;
    }

    setState(() {
      isAnalyzing = true;
      clearAnalysis();
      choseWholePlaylist = wholePlaylist;
    });

    try {
      final source = context.read<DownloadSource>();
      if (SpotifyService.isSpotifyUrl(url)) {
        // Se resuelve aparte de YouTube: analiza el enlace de Spotify (sin
        // tocar el servidor propio) y después busca en YouTube el
        // equivalente de cada pista, una por una, por proximidad de
        // duración — nunca por título/artista. El resultado elegido se
        // enseña siempre antes de descargar; nada se resuelve en silencio.
        final spotify = await spotifyService.analyze(url);
        final matches = await matchSpotifyTracks(
          spotify.tracks,
          source,
          onProgress: (done, total) {
            if (mounted) setState(() => matchProgress = (done: done, total: total));
          },
        );
        if (!mounted) return;
        setState(() {
          analyzedKind = ImportUrlKind.spotify;
          analyzedSpotify = spotify;
          analyzedSpotifyMatches = matches;
        });
      } else if (wholePlaylist ?? looksLikePlaylist(url)) {
        final playlist = await source.resolvePlaylist(url);
        if (!mounted) return;
        setState(() {
          analyzedKind = ImportUrlKind.playlist;
          analyzedPlaylist = playlist;
        });
      } else {
        final track = await source.resolve(wholePlaylist == false ? songOnlyUrl(url) : url);
        if (!mounted) return;
        setState(() {
          analyzedKind = ImportUrlKind.video;
          analyzedTrack = track;
        });
      }
    } on DownloadSourceException catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = localizedErrorReport(AppLocalizations.of(context)!, e);
        errorIsOffline = e.kind == DownloadSourceErrorKind.network;
      });
    } catch (e) {
      if (!mounted) return;
      // El texto crudo al log; la pantalla sólo ve la frase y el código.
      appLog('ImportScreen: fallo al analizar el enlace (${e.runtimeType}) -> $e');
      final l10n = AppLocalizations.of(context)!;
      final report = localizedErrorReport(l10n, e, area: 'IMP');
      setState(() {
        errorMessage = SpotifyService.isSpotifyUrl(url) ? report : l10n.importAnalyzeError(report);
      });
    } finally {
      // Un único punto de reset — la pantalla que reemplaza a ésta (la vieja
      // add_from_youtube_screen.dart) tenía un bug justo por resetear el
      // flag en cada `return` en vez de en un solo `finally`.
      if (mounted) {
        setState(() {
          isAnalyzing = false;
          matchProgress = null;
        });
      }
      // El servidor acaba de responder con éxito: buen momento, sin necesidad
      // de un polling propio, para vaciar lo que haya quedado en la lista de
      // espera de una vez anterior en la que no respondía.
      if (mounted && errorMessage == null) {
        context.read<DownloadProvider>().retryPendingImports();
      }
    }
  }

  Future<void> saveForLater() async {
    final url = sanitizeUrlInput(urlController.text);
    if (url.isEmpty) return;
    final isPlaylist = choseWholePlaylist ?? looksLikePlaylist(url);
    final pendingUrl = choseWholePlaylist == false ? songOnlyUrl(url) : url;

    final choice = await pickTargetPlaylist(context, kind: Playlist.kindLocal);
    if (choice == null || !mounted) return;
    final playlistId = await resolveTargetPlaylistId(context, choice);
    if (playlistId == null || !mounted) return;

    final provider = context.read<DownloadProvider>();
    final added = await provider.addPendingImport(
      sourceUrl: pendingUrl,
      playlistId: playlistId,
      isPlaylist: isPlaylist,
    );
    if (!mounted) return;

    setState(clearAnalysis);
    urlController.clear();

    final l10n = AppLocalizations.of(context)!;
    showImportSnack(
      added ? l10n.importSavedForLaterSnack : l10n.importAlreadyInWaitlistSnack,
    );
  }

  Future<void> saveAsReferences(
    PlaylistDestination destination,
    List<RemoteTrack> tracks, {
    String suffix = '',
  }) async {
    final saved = await saveRemoteTracksToOnlinePlaylist(context, destination, tracks, suffix: suffix);
    if (saved < 0 || !mounted) return;
    setState(clearAnalysis);
    urlController.clear();
  }

  Future<void> downloadTrack(RemoteTrack track) async {
    final destination = await pickPlaylistDestination(context);
    if (destination == null || !mounted) return;
    if (destinationActionForKind(destination.kind) == DestinationAction.saveReferences) {
      await saveAsReferences(destination, [track]);
      return;
    }
    final playlistId = destination.id;

    final provider = context.read<DownloadProvider>();
    final added = await provider.enqueueTrack(
      track,
      playlistId: playlistId,
      // Viene de /resolve — la vista previa YA es la metadata definitiva,
      // así que el worker no debe volver a resolverla (DD6).
      metadataComplete: true,
    );
    if (!mounted) return;

    setState(clearAnalysis);
    urlController.clear();
    provider.processQueue();

    final l10n = AppLocalizations.of(context)!;
    showImportSnack(added ? l10n.searchAddedToQueueSnack(track.title) : l10n.searchAlreadyQueuedSnack);
  }

  Future<void> downloadPlaylist(RemotePlaylist playlist) async {
    final destination = await pickPlaylistDestination(context, suggestedName: playlist.name);
    if (destination == null || !mounted) return;
    if (destinationActionForKind(destination.kind) == DestinationAction.saveReferences) {
      await saveAsReferences(destination, playlist.entries);
      return;
    }

    // Si se crea una playlist nueva a partir de esta importación, guardamos
    // la URL de origen — es lo que activa "Actualizar desde YouTube" en
    // playlist_detail_screen.dart. Si el destino es una playlist YA
    // existente, no la tocamos: podría no ser de origen YouTube.
    final isNewPlaylist = destination.isNew;
    final playlistId = destination.id;
    if (isNewPlaylist && playlist.sourceUrl.isNotEmpty) {
      await context.read<MusicProvider>().updatePlaylistUrl(playlistId, playlist.sourceUrl);
    }

    final provider = context.read<DownloadProvider>();
    final added = await provider.enqueuePlaylist(playlist, playlistId: playlistId);
    if (!mounted) return;

    setState(clearAnalysis);
    urlController.clear();
    provider.processQueue();

    final l10n = AppLocalizations.of(context)!;
    showImportSnack(
      l10n.importSongsQueuedSnack(added),
    );
  }

  Future<void> reviewSpotifyMatch(int index) async {
    final matches = analyzedSpotifyMatches;
    if (matches == null || index >= matches.length) return;
    final m = matches[index];
    final result = await showMatchAlternativesSheet(
      context,
      title: '${m.original.artist} - ${m.original.title}',
      current: currentCandidateOf(m),
      alternatives: m.alternatives,
    );
    if (result == null || !mounted || analyzedSpotifyMatches != matches) return;
    setState(() {
      analyzedSpotifyMatches = [...matches]..[index] = applyMatchSheetResult(m, result);
    });
  }

  Future<void> downloadSpotifyMatches(SpotifyAnalysisResult spotify, List<SpotifyMatch> matches) async {
    final acceptable = matches.where((m) => m.isAcceptable).toList();
    if (acceptable.isEmpty) return;

    final destination = await pickPlaylistDestination(
      context,
      suggestedName: spotify.isCollection ? spotify.name : null,
    );
    if (destination == null || !mounted) return;
    final skipped = matches.length - acceptable.length;
    final l10n = AppLocalizations.of(context)!;
    if (destinationActionForKind(destination.kind) == DestinationAction.saveReferences) {
      await saveAsReferences(
        destination,
        [for (final m in acceptable) m.youtubeTrack!],
        suffix: skipped == 0 ? '' : l10n.importSpotifySkippedSuffix(skipped),
      );
      return;
    }
    final playlistId = destination.id;

    final provider = context.read<DownloadProvider>();
    var added = 0;
    for (final match in acceptable) {
      final ok = await provider.enqueueTrack(
        match.youtubeTrack!,
        playlistId: playlistId,
        sourceType: 'spotify',
        // El match viene de /search (extract_flat): mismo motivo que la
        // pestaña de búsqueda (DD6) — se resuelve en el worker antes de
        // bajar nada, no aquí.
        metadataComplete: false,
      );
      if (ok) added++;
    }
    if (!mounted) return;

    setState(clearAnalysis);
    urlController.clear();
    provider.processQueue();

    showImportSnack(
      skipped == 0
          ? l10n.importSongsQueuedSnack(added)
          : l10n.importSongsQueuedSnack(added) + l10n.importSpotifySkippedSuffix(skipped),
    );
  }

  void showImportSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 3)),
    );
  }
}
