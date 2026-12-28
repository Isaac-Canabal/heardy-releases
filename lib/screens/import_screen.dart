import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/download_provider.dart';
import '../providers/music_provider.dart';
import '../services/download_source.dart';
import '../services/friendly_error.dart';
import '../services/spotify_match.dart';
import '../services/spotify_service.dart';
import '../theme/app_theme.dart';
import '../widgets/download_progress_card.dart';
import '../widgets/match_alternatives_sheet.dart';
import '../l10n/app_localizations.dart';
import '../models/guide.dart';
import '../widgets/guide_target.dart';
import '../theme/app_colors.dart';
import 'logic/import_flow_mixin.dart';

/// "Pegar URL → vista previa → elegir playlist → encolar", plus the live
/// queue underneath. This is the second way music enters the library —
/// downloads land in the same SAF folder and go through the same
/// [DatabaseHelper]/[LibraryScanService] path as anything the user copies in
/// by hand (see CLAUDE.md DD2/DD3).
///
/// Talks to the server **only** through [DownloadSource] (never FastAPI
/// directly) and to the queue only through [DownloadProvider] — this screen
/// has no idea a Python process exists.
class ImportScreen extends StatefulWidget {
  /// Inyectable por lo mismo que [DownloadSource]/[DownloadProvider] lo son:
  /// permite un test que ejercite el flujo de Spotify entero sin red, con
  /// un fake que sustituya el scraping real. `SpotifyService` no pasa por
  /// `Provider` como las otras dependencias porque no tiene una interfaz
  /// abstracta que justifique una — solo existe una implementación real, y
  /// esto le basta para ser sustituible en pruebas.
  final SpotifyService spotifyService;

  ImportScreen({super.key, SpotifyService? spotifyService}) : spotifyService = spotifyService ?? SpotifyService();

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> with ImportFlowMixin {
  @override
  SpotifyService get spotifyService => widget.spotifyService;


  @override
  Widget build(BuildContext context) {
    final libraryRootUri = context.watch<MusicProvider>().libraryRootUri;
    final l10n = AppLocalizations.of(context)!;

    if (libraryRootUri == null) return _buildNoFolderState();

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(
              l10n.importScreenTitle,
              style: TextStyle(color: AppColors.onSurface, fontFamily: AppTheme.displayFont, fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.5),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Row(
              children: [
                Expanded(
                  child: GuideTarget(GuideTargetId.linkField, child: TextField(
                    key: const Key('import_url_field'),
                    controller: urlController,
                    style: TextStyle(color: AppColors.onSurface),
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    onSubmitted: (_) => analyzeUrl(),
                    decoration: InputDecoration(
                      hintText: l10n.importUrlHint,
                      prefixIcon: Icon(Icons.link_rounded, color: AppTheme.primaryLight),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.content_paste_rounded, size: 18),
                        tooltip: l10n.importPasteTooltip,
                        onPressed: pasteFromClipboard,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  )),
                ),
                const SizedBox(width: 10),
                GuideTarget(GuideTargetId.analyzeLink, child: Material(
                  key: const Key('analyze_button'),
                  color: AppTheme.primary,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: isAnalyzing ? null : analyzeUrl,
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: isAnalyzing
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onPrimary),
                            )
                          : Icon(Icons.search_rounded, color: AppColors.onPrimary, size: 20),
                    ),
                  ),
                )),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
              children: [
                if (isAnalyzing && matchProgress != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.importMatchingProgress(matchProgress!.done, matchProgress!.total),
                          style: TextStyle(color: AppColors.ink(0.7), fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(value: matchProgress!.done / matchProgress!.total),
                      ],
                    ),
                  ),
                if (errorMessage != null)
                  _buildErrorBanner(errorMessage!, onSaveForLater: errorIsOffline ? saveForLater : null),
                if (analyzedKind == ImportUrlKind.video && analyzedTrack != null)
                  _buildTrackPreview(analyzedTrack!),
                if (analyzedKind == ImportUrlKind.playlist && analyzedPlaylist != null)
                  _buildPlaylistPreview(analyzedPlaylist!),
                if (analyzedKind == ImportUrlKind.spotify && analyzedSpotify != null && analyzedSpotifyMatches != null)
                  _buildSpotifyPreview(analyzedSpotify!, analyzedSpotifyMatches!),
                _buildQueueSection(),
                _buildPendingImportsSection(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoFolderState() {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.folder_off_rounded, size: 56, color: AppColors.ink(0.3)),
            const SizedBox(height: 16),
            Text(
              l10n.importNoFolderTitle,
              style: TextStyle(color: AppColors.onSurface, fontSize: 16, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.importNoFolderBody,
              style: TextStyle(color: AppColors.ink(0.5), fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String message, {VoidCallback? onSaveForLater}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(message, style: TextStyle(color: AppColors.dangerText, fontSize: 13, height: 1.35)),
              ),
            ],
          ),
          if (onSaveForLater != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('save_for_later_button'),
              onPressed: onSaveForLater,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.onSurface,
                side: BorderSide(color: AppColors.ink(0.3)),
              ),
              icon: const Icon(Icons.schedule_rounded, size: 16),
              label: Text(AppLocalizations.of(context)!.importSaveForLaterButton),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPendingImportsSection() {
    final downloadProvider = context.watch<DownloadProvider>();
    final pending = downloadProvider.pendingImports;
    if (pending.isEmpty) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final musicProvider = context.watch<MusicProvider>();
    String playlistName(String id) {
      for (final p in musicProvider.playlists) {
        if (p.id == id) return p.name;
      }
      return l10n.importDeletedPlaylistFallback;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.schedule_rounded, color: AppColors.ink(0.5), size: 15),
              const SizedBox(width: 6),
              Text(
                l10n.importWaitlistTitle,
                style: TextStyle(color: AppColors.ink(0.5), fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => downloadProvider.retryPendingImports(),
                child: Text(l10n.importRetryNowButton),
              ),
            ],
          ),
          ...pending.map((p) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  decoration: AppTheme.glassCard(),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Icon(
                        p.isPlaylist ? Icons.queue_music_rounded : Icons.music_note_rounded,
                        color: AppColors.ink(0.4),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.sourceUrl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: AppColors.onSurface, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '→ ${playlistName(p.playlistId)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: AppColors.ink(0.45), fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded, color: AppColors.ink(0.4), size: 18),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => downloadProvider.removePendingImport(p.id),
                      ),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildTrackPreview(RemoteTrack track) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: AppTheme.glassCard(),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Thumb(url: track.thumbnailUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.onSurface, fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.ink(0.55), fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppTheme.formatDuration(track.durationSeconds),
                      style: TextStyle(color: AppColors.ink(0.4), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: GuideTarget(GuideTargetId.addLinkToPlaylist, child: ElevatedButton.icon(
              key: const Key('download_track_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: AppColors.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.playlist_add_rounded, size: 18),
              label: Text(l10n.importDownloadButton),
              onPressed: () => downloadTrack(track),
            )),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaylistPreview(RemotePlaylist playlist) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: AppTheme.glassCard(),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: AppTheme.primaryGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.queue_music_rounded, color: AppColors.onPrimary, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      playlist.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.onSurface, fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.importVideosCount(playlist.entries.length),
                      style: TextStyle(color: AppColors.ink(0.55), fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: GuideTarget(GuideTargetId.addLinkToPlaylist, child: ElevatedButton.icon(
              key: const Key('download_playlist_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: AppColors.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.playlist_add_rounded, size: 18),
              label: Text(l10n.importDownloadCountButton(playlist.entries.length)),
              onPressed: playlist.entries.isEmpty ? null : () => downloadPlaylist(playlist),
            )),
          ),
        ],
      ),
    );
  }

  Widget _buildSpotifyPreview(SpotifyAnalysisResult spotify, List<SpotifyMatch> matches) {
    final l10n = AppLocalizations.of(context)!;
    final acceptable = matches.where((m) => m.isAcceptable).length;
    final doubtful = matches.where((m) => m.isDoubtful).length;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: AppTheme.glassCard(),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Thumb(url: spotify.thumbnailUrl ?? '', size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.podcasts_rounded, color: AppColors.spotify, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          'Spotify',
                          style: TextStyle(color: AppColors.spotify, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      spotify.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.onSurface, fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    if (spotify.subtitle != null)
                      Text(
                        spotify.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.ink(0.55), fontSize: 13),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (spotify.isIncomplete) ...[
            const SizedBox(height: 10),
            Container(
              key: const Key('spotify_incomplete_notice'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.orangeAccent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, color: AppColors.warning, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.importSpotifyIncomplete(spotify.itemsRead ?? spotify.tracks.length, spotify.expectedTotal!),
                      style: TextStyle(color: AppColors.ink70, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          // El resultado elegido en YouTube para cada pista se enseña
          // siempre acá, antes de descargar nada — nunca se resuelve en
          // silencio (ver CLAUDE.md, Fase 8).
          for (var i = 0; i < matches.length; i++)
            _SpotifyMatchRow(
              key: Key('spotify_match_row_$i'),
              match: matches[i],
              onTap: spotifyMatchIsReviewable(matches[i]) ? () => reviewSpotifyMatch(i) : null,
            ),
          const SizedBox(height: 4),
          Text(
            acceptable == matches.length
                ? l10n.importSpotifyGoodMatchSummary(acceptable, matches.length)
                : l10n.importSpotifyPartialMatchSummary(acceptable, matches.length),
            style: TextStyle(color: AppColors.ink(0.45), fontSize: 12),
          ),
          if (doubtful > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.importSpotifyDoubtfulHint(doubtful),
                key: const Key('spotify_doubtful_hint'),
                style: TextStyle(color: AppColors.warning, fontSize: 12),
              ),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: GuideTarget(GuideTargetId.addLinkToPlaylist, child: ElevatedButton.icon(
              key: const Key('download_spotify_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: AppColors.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.playlist_add_rounded, size: 18),
              label: Text(acceptable == 0 ? l10n.importSpotifyNoMatchesButton : l10n.importDownloadCountButton(acceptable)),
              onPressed: acceptable == 0 ? null : () => downloadSpotifyMatches(spotify, matches),
            )),
          ),
        ],
      ),
    );
  }

  Widget _buildQueueSection() {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<DownloadProvider>();
    final current = provider.current;
    final pending = provider.queue.where((j) => current == null || j.queueId != current.queueId).toList();
    final failures = provider.failures;

    if (current == null && pending.isEmpty && failures.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (current != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: DownloadProgressCard(
              title: current.displayTitle,
              subtitle: current.artist,
              phase: provider.phase,
              progress: provider.progress,
              queueRemaining: pending.length,
              onCancel: () => provider.cancelJob(current.queueId),
              onCancelAll: provider.cancelAll,
            ),
          ),
        if (current == null && pending.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Text(
                  l10n.importQueueSectionTitle,
                  style: TextStyle(color: AppColors.ink(0.5), fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                TextButton(
                  onPressed: provider.cancelAll,
                  child: Text(l10n.importCancelAllButton),
                ),
              ],
            ),
          ),
        ...pending.map((job) => _QueueItemRow(
              job: job,
              onCancel: () => provider.cancelJob(job.queueId),
            )),
        if (failures.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                l10n.importFailuresTitle,
                style: TextStyle(color: AppColors.ink(0.5), fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              TextButton(onPressed: provider.clearFailures, child: Text(l10n.importDismissButton)),
            ],
          ),
          ...failures.map((f) => _FailureRow(failure: f)),
        ],
      ],
    );
  }
}

/// Una fila del emparejamiento Spotify -> YouTube: el original y en qué se
/// convirtió, con el semáforo de confianza que decide si entra en el lote.
class _SpotifyMatchRow extends StatelessWidget {
  final SpotifyMatch match;
  final VoidCallback? onTap;
  const _SpotifyMatchRow({super.key, required this.match, this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final (icon, color, label) = switch (spotifyRowStatus(match)) {
      SpotifyRowStatus.good => (Icons.check_circle_rounded, AppColors.success, l10n.importMatchGood(match.durationDiffSeconds!)),
      SpotifyRowStatus.review => (
          Icons.warning_amber_rounded,
          AppColors.caution,
          l10n.importMatchReview(match.durationDiffSeconds!),
        ),
      SpotifyRowStatus.doubtful => (
          Icons.help_outline_rounded,
          AppColors.warning,
          l10n.importMatchDoubtful(match.durationDiffSeconds!),
        ),
      SpotifyRowStatus.discarded => (Icons.block_rounded, AppColors.ink38, l10n.importMatchDiscarded),
      SpotifyRowStatus.none => (Icons.block_rounded, AppColors.danger, l10n.importMatchNone),
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${match.original.artist} - ${match.original.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.onSurface, fontSize: 13, fontWeight: FontWeight.w600),
                ),
                if (match.youtubeTrack != null)
                  Text(
                    '→ ${match.youtubeTrack!.artist} - ${match.youtubeTrack!.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.ink(0.5), fontSize: 12),
                  )
                else
                  Text(
                    l10n.importMatchNoResult,
                    style: TextStyle(color: AppColors.ink(0.4), fontSize: 12),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
          if (onTap != null) Icon(Icons.chevron_right_rounded, color: AppColors.ink(0.35), size: 18),
        ],
      ),
    ),
    );
  }
}

class _QueueItemRow extends StatelessWidget {
  final DownloadJob job;
  final VoidCallback onCancel;

  const _QueueItemRow({required this.job, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: AppTheme.glassCard(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            _Thumb(url: job.thumbnailUrl, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    job.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.onSurface, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  if (job.artist.isNotEmpty)
                    Text(
                      job.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.ink(0.45), fontSize: 11),
                    ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.close_rounded, color: AppColors.ink(0.4), size: 18),
              visualDensity: VisualDensity.compact,
              onPressed: onCancel,
            ),
          ],
        ),
      ),
    );
  }
}

class _FailureRow extends StatelessWidget {
  final DownloadFailure failure;
  const _FailureRow({required this.failure});

  @override
  Widget build(BuildContext context) {
    // Un aviso de cuota no es un fallo del trabajo: sigue en la cola y se
    // reintentará solo cuando pase el tiempo indicado. Se distingue con
    // ámbar en vez de rojo para no leerse como "esto se rompió".
    final isWaitNotice = failure.retryAfterSeconds != null;
    final MaterialColor base = isWaitNotice ? Colors.amber : Colors.red;
    final skinTint = AppColors.skin == null ? null : (isWaitNotice ? AppColors.caution : AppColors.danger);
    final Color tint = skinTint ?? base;
    final Color text = skinTint ?? base.shade100;
    final icon = isWaitNotice
        ? Icons.hourglass_bottom_rounded
        : (failure.permanent ? Icons.block_rounded : Icons.wifi_off_rounded);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tint.withValues(alpha: 0.2)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: text, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    failure.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.onSurface, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    failure.error != null
                        ? localizedFriendlyError(AppLocalizations.of(context)!, failure.error!).message
                        : failure.message,
                    style: TextStyle(color: text, fontSize: 11),
                  ),
                  if (failure.code != null)
                    Text(
                      AppLocalizations.of(context)!.errorCodeLine(failure.code!),
                      style: TextStyle(color: text.withValues(alpha: 0.7), fontSize: 10),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final String url;
  final double size;
  const _Thumb({required this.url, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final radius = size >= 48 ? 10.0 : 8.0;
    if (url.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(gradient: AppTheme.primaryGradient),
          child: Icon(Icons.music_note_rounded, color: AppColors.onPrimary70, size: size * 0.4),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(gradient: AppTheme.primaryGradient),
          child: Icon(Icons.music_note_rounded, color: AppColors.onPrimary70, size: size * 0.4),
        ),
      ),
    );
  }
}
