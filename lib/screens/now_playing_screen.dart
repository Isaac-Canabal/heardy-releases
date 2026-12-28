import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:palette_generator/palette_generator.dart';
import '../models/now_playing_layout.dart';
import '../services/audio_player_handler.dart';
import '../services/overlap_view.dart';
import '../widgets/overlap_cover_stack.dart';
import '../services/explore_logic.dart';
import '../services/playback_speed_logic.dart';
import '../services/sleep_timer_logic.dart';
import '../widgets/marquee_title.dart';
import '../providers/settings_provider.dart';
import '../theme/app_fonts.dart';
import '../theme/app_theme.dart';
import '../theme/area_colors.dart';
import '../widgets/max_width_center.dart';
import '../widgets/mix_split_lyrics.dart';
import '../l10n/app_localizations.dart';
import '../services/stream_queue_logic.dart';
import '../services/waveform_defaults.dart';
import '../widgets/waveform_seek_bar.dart';
import '../models/guide.dart';
import '../widgets/guide_target.dart';
import '../theme/app_colors.dart';
import 'logic/now_playing_mixin.dart';
import 'logic/lyrics_mixin.dart';

const Color kNowPlayingFallbackColor = Color(0xFF1E1E1E);

/// Color dominante de una carátula, para el degradado de fondo. Compartido
/// por esta pantalla y el panel de escritorio; nunca lanza — sin carátula, o
/// si falla la extracción, devuelve el gris neutro de siempre. `size` le
/// pide a PaletteGenerator una miniatura en vez de la imagen a resolución
/// completa, que es la mitad del costo. [artUrl] (stream, sin archivo local)
/// la baja por red; si falla, cae al gris neutro.
Future<Color> dominantColorForArt(String artPath, {String? artUrl}) async {
  final ImageProvider provider;
  if (artPath.isNotEmpty) {
    final file = File(artPath);
    if (!file.existsSync()) return kNowPlayingFallbackColor;
    provider = FileImage(file);
  } else if (artUrl != null) {
    provider = NetworkImage(artUrl);
  } else {
    return kNowPlayingFallbackColor;
  }
  try {
    final palette = await PaletteGenerator.fromImageProvider(
      provider,
      size: const Size(100, 100),
      maximumColorCount: 12,
    );
    return palette.dominantColor?.color ??
        palette.darkMutedColor?.color ??
        palette.darkVibrantColor?.color ??
        kNowPlayingFallbackColor;
  } catch (e) {
    print('Error extracting dominant color: $e');
    return kNowPlayingFallbackColor;
  }
}

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> with NowPlayingMixin {
  @override
  Widget build(BuildContext context) {
    final audioHandler = Provider.of<AudioPlayerHandler>(context);
    final settings = context.watch<SettingsProvider>();
    final controls = resolvePlaybackControlColors(
      settings.areaColor(ColorArea.playbackControls),
      accent: AppTheme.playerAccent,
    );
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: AppColors.base,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.keyboard_arrow_down,
            size: 30,
            color: AppColors.onSurface,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: StreamBuilder<MediaItem?>(
          stream: audioHandler.mediaItem,
          builder: (context, snapshot) {
            final item = snapshot.data;
            final playlistId = item?.extras?['playlist_id'] as String?;
            final playlistName = item?.album ?? '';
            final label = playlistName.isNotEmpty
                ? 'Reproduciendo desde $playlistName'
                : 'Reproduciendo';
            final text = Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.ink70,
                fontSize: 14,
                letterSpacing: 1.1,
              ),
            );
            if (playlistId == null || playlistId.isEmpty) return text;
            return InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => Navigator.of(
                context,
              ).pushNamed('/playlist', arguments: playlistId),
              child: text,
            );
          },
        ),
        centerTitle: true,
        actions: [
          StreamBuilder<PlaybackState>(
            stream: audioHandler.playbackState,
            builder: (context, stateSnapshot) {
              final state = stateSnapshot.data;
              final isShuffleActive =
                  state?.shuffleMode == AudioServiceShuffleMode.all;
              final isRepeatActive =
                  (state?.repeatMode ?? AudioServiceRepeatMode.none) !=
                  AudioServiceRepeatMode.none;

              return StreamBuilder<Duration?>(
                stream: audioHandler.sleepTimerStream,
                initialData: audioHandler.sleepTimerRemainingNow,
                builder: (context, sleepSnapshot) {
                  final isActive =
                      isShuffleActive ||
                      isRepeatActive ||
                      sleepSnapshot.data != null ||
                      audioHandler.sleepTracksRemaining.value != null ||
                      !isDefaultPlayback(
                        audioHandler.player.speed,
                        audioHandler.player.pitch,
                      );

                  return IconButton(
                    icon: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(Icons.more_vert, color: AppColors.onSurface),
                        if (isActive)
                          Positioned(
                            right: -1,
                            top: -1,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppTheme.playerAccent,
                              ),
                            ),
                          ),
                      ],
                    ),
                    onPressed: () =>
                        showPlayerOptions(context, audioHandler),
                  );
                },
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<MediaItem?>(
        stream: audioHandler.mediaItem,
        builder: (context, mediaSnapshot) {
          final mediaItem = mediaSnapshot.data;
          if (mediaItem == null) {
            return Center(
              child: Text(
                l10n.nowPlayingNoMusic,
                style: TextStyle(color: AppColors.ink54),
              ),
            );
          }

          trackCover(mediaItem);

          return AnimatedContainer(
            duration: const Duration(milliseconds: 600),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.artTint(dominantColor),
                  AppColors.artBase,
                ],
                stops: const [0.0, 0.85],
              ),
            ),
            child: SafeArea(
              // El fondo con degradado queda a todo lo ancho a propósito (se
              // ve bien incluso en una ventana de escritorio muy ancha); lo
              // que se centra con un ancho máximo es sólo esta columna de
              // contenido — ver W3 del plan de escritorio.
              child: MaxWidthCenter(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final artSize = phoneArtSize(
                      settings.nowPlayingArtSize,
                      maxWidth: constraints.maxWidth,
                      maxHeight: constraints.maxHeight,
                      textScale: MediaQuery.textScalerOf(context).scale(1),
                    );
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (final block in settings.nowPlayingBlockOrder)
                          KeyedSubtree(
                            key: ValueKey(block),
                            child: _buildBlock(
                              context,
                              block,
                              audioHandler: audioHandler,
                              mediaItem: mediaItem,
                              settings: settings,
                              controls: controls,
                              l10n: l10n,
                              artSize: artSize,
                            ),
                          ),
                        const SizedBox(height: 10),
                      ],
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBlock(
    BuildContext context,
    NowPlayingBlock block, {
    required AudioPlayerHandler audioHandler,
    required MediaItem mediaItem,
    required SettingsProvider settings,
    required PlaybackControlColors controls,
    required AppLocalizations l10n,
    required double artSize,
  }) {
    return switch (block) {
      NowPlayingBlock.art => _buildArtBlock(audioHandler, mediaItem, artSize),
      NowPlayingBlock.info => _buildInfoBlock(
        audioHandler,
        mediaItem,
        settings,
        l10n,
        settings.nowPlayingTitleAlign,
      ),
      NowPlayingBlock.actions => _buildActionsBlock(
        context,
        audioHandler,
        mediaItem,
        l10n,
      ),
      NowPlayingBlock.seekBar => _buildSeekBlock(
        audioHandler,
        mediaItem,
        controls,
      ),
      NowPlayingBlock.controls => _buildControlsBlock(
        audioHandler,
        controls,
        l10n,
        showSeekButtons: settings.showSeekButtons,
      ),
    };
  }

  Widget _buildArtBlock(
    AudioPlayerHandler audioHandler,
    MediaItem mediaItem,
    double artSize,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32.0),
      child: Card(
        elevation: 16,
        shadowColor: dominantColor.withValues(alpha: 0.3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: OverlapCoverStack(
          item: mediaItem,
          overlap: audioHandler.overlapView,
          size: artSize,
          coverBuilder: (context, item) => ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: _buildAlbumArt(item, artSize),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoBlock(
    AudioPlayerHandler audioHandler,
    MediaItem realItem,
    SettingsProvider settings,
    AppLocalizations l10n,
    NowPlayingTitleAlign titleAlign,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: ValueListenableBuilder<OverlapView?>(
        valueListenable: audioHandler.overlapView,
        builder: (context, view, _) {
          final mediaItem = displayedMediaItem(realItem, view);
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Column(
              key: ValueKey<String>(mediaItem.id),
              crossAxisAlignment: titleAlign.crossAxis,
              children: [
          MarqueeTitle(
            mediaItem.title,
            textAlign: titleAlign.textAlign,
            style: TextStyle(
              color: resolveAreaColor(
                settings.areaColor(ColorArea.nowPlayingTitle),
                AppColors.onSurface,
              ),
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          ArtistLink(
            label: mediaItem.artist ?? l10n.commonUnknownArtist,
            busy: openingArtist,
            onTap: (mediaItem.artist ?? '').trim().isEmpty
                ? null
                : () => openArtist(mediaItem.artist!),
          ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionsBlock(
    BuildContext context,
    AudioPlayerHandler audioHandler,
    MediaItem mediaItem,
    AppLocalizations l10n,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          GuideTarget(GuideTargetId.lyrics, child: ElevatedButton.icon(
            icon: Icon(
              Icons.lyrics_outlined,
              size: 18,
              color: AppColors.onSurface,
            ),
            label: Text(
              l10n.nowPlayingLyricsButton,
              style: TextStyle(
                color: AppColors.onSurface,
                fontSize: 13,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.onSurface.withValues(
                alpha: 0.08,
              ),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 10,
              ),
            ),
            onPressed: () => showLyricsSheet(
              context,
              audioHandler,
              mediaItem,
              dominantColor,
            ),
          )),
          const SizedBox(width: 16),
          ElevatedButton.icon(
            icon: Icon(
              Icons.queue_music,
              size: 18,
              color: AppColors.onSurface,
            ),
            label: Text(
              l10n.nowPlayingQueueButton,
              style: TextStyle(
                color: AppColors.onSurface,
                fontSize: 13,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.onSurface.withValues(
                alpha: 0.08,
              ),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 10,
              ),
            ),
            onPressed: () => showQueueSheet(
              context,
              audioHandler,
            ),
          ),
          if (showsPhoneAddButton(mediaItem)) ...[
            const SizedBox(width: 16),
            ElevatedButton.icon(
              key: const Key('now_playing_add_button'),
              icon: Icon(
                Icons.playlist_add,
                size: 18,
                color: AppColors.onSurface,
              ),
              label: Text(
                l10n.nowPlayingAddButton,
                style: TextStyle(
                  color: AppColors.onSurface,
                  fontSize: 13,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.onSurface.withValues(
                  alpha: 0.08,
                ),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
              ),
              onPressed: () => addCurrentToPlaylist(mediaItem),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSeekBlock(
    AudioPlayerHandler audioHandler,
    MediaItem mediaItem,
    PlaybackControlColors controls,
  ) {
    return WaveformSeekSection(
      activeColor: controls.accent,
      mediaItem: mediaItem,
      positionStream: audioHandler.player.positionStream,
      onSeek: audioHandler.seek,
    );
  }

  Widget _buildControlsBlock(
    AudioPlayerHandler audioHandler,
    PlaybackControlColors controls,
    AppLocalizations l10n, {
    required bool showSeekButtons,
  }) {
    return StreamBuilder<PlaybackState>(
      stream: audioHandler.playbackState,
      builder: (context, stateSnapshot) {
        final state = stateSnapshot.data;
        final playing = state?.playing ?? false;

        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 16.0,
          ),
          child: Row(
            mainAxisAlignment:
                MainAxisAlignment.spaceEvenly,
            children: [
              // Every control sits in a 68-tall box (matching the play/pause
              // circle) so the Row centers all five on the exact same line —
              // IconButton's own minimum tap target height varies with iconSize
              // (26 vs 36), which otherwise throws off the optical center.
              if (showSeekButtons)
                SizedBox(
                  height: 68,
                  child: Center(
                    child: IconButton(
                      icon: Icon(
                        Icons.replay_5,
                        color: controls.secondaryIcon,
                        size: 26,
                      ),
                      tooltip: l10n.nowPlayingRewind5,
                      onPressed: () =>
                          audioHandler.seekRelative(
                            const Duration(seconds: -5),
                          ),
                    ),
                  ),
                ),
              SizedBox(
                height: 68,
                child: Center(
                  child: IconButton(
                    icon: Icon(
                      Icons.skip_previous,
                      color: controls.icon,
                      size: 36,
                    ),
                    onPressed: () =>
                        audioHandler.skipToPrevious(),
                  ),
                ),
              ),
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: controls.playButton,
                ),
                child: IconButton(
                  icon: Icon(
                    playing
                        ? Icons.pause
                        : Icons.play_arrow,
                    color: controls.playIcon,
                    size: 36,
                  ),
                  onPressed: () {
                    if (playing) {
                      audioHandler.pause();
                    } else {
                      audioHandler.play();
                    }
                  },
                ),
              ),
              SizedBox(
                height: 68,
                child: Center(
                  child: IconButton(
                    icon: Icon(
                      Icons.skip_next,
                      color: controls.icon,
                      size: 36,
                    ),
                    onPressed: () =>
                        audioHandler.skipToNext(),
                  ),
                ),
              ),
              if (showSeekButtons)
                SizedBox(
                  height: 68,
                  child: Center(
                    child: IconButton(
                      icon: Icon(
                        Icons.forward_5,
                        color: controls.secondaryIcon,
                        size: 26,
                      ),
                      tooltip: l10n.nowPlayingForward5,
                      onPressed: () =>
                          audioHandler.seekRelative(
                            const Duration(seconds: 5),
                          ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAlbumArt(MediaItem item, double size) {
    final artPath = item.extras?['artPath'] as String? ?? '';
    return SmartAlbumArt(
      artPath: artPath,
      artUrl: remoteArtUrlFor(artPath, item.artUri),
      title: item.title,
      size: size,
    );
  }
}

/// Selector del temporizador de sueño. De nivel superior (no un método de
/// la pantalla) porque el panel de escritorio lo abre también.
void showSleepTimerPicker(
  BuildContext context,
  AudioPlayerHandler audioHandler,
) {
  final l10n = AppLocalizations.of(context)!;
  showModalBottomSheet(
    context: context,
    backgroundColor: AppColors.sheet,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.nowPlayingSleepTimerTitle,
                style: TextStyle(
                  color: AppColors.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ...[15, 30, 45, 60].map((minutes) {
                    return ActionChip(
                      label: Text(
                        '$minutes min',
                        style: TextStyle(color: AppColors.onSurface),
                      ),
                      backgroundColor: AppColors.ink(0.08),
                      onPressed: () {
                        audioHandler.startSleepTimer(
                          Duration(minutes: minutes),
                        );
                        Navigator.of(sheetContext).pop();
                      },
                    );
                  }),
                  // Peer chip, not a buried link below the presets — same visual
                  // weight so a custom duration is just as discoverable.
                  ActionChip(
                    avatar: Icon(
                      Icons.edit_outlined,
                      size: 16,
                      color: AppTheme.playerAccent,
                    ),
                    label: Text(
                      l10n.nowPlayingCustomChip,
                      style: TextStyle(color: AppTheme.playerAccent),
                    ),
                    backgroundColor: AppTheme.playerAccent.withValues(alpha: 0.12),
                    onPressed: () async {
                      Navigator.of(sheetContext).pop();
                      final customMinutes = await _promptCustomMinutes(context);
                      if (customMinutes != null) {
                        audioHandler.startSleepTimer(
                          Duration(minutes: customMinutes),
                        );
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                l10n.sleepAfterTracksSection,
                style: TextStyle(color: AppColors.ink70, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in const [1, 2, 3, 5, 10])
                    ActionChip(
                      label: Text(
                        l10n.sleepTracksChip(clampSleepTracks(n)),
                        style: TextStyle(color: AppColors.onSurface),
                      ),
                      backgroundColor: AppColors.ink(0.08),
                      onPressed: () {
                        audioHandler.startSleepAfterTracks(n);
                        Navigator.of(sheetContext).pop();
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<int?> _promptCustomMinutes(BuildContext context) {
  final l10n = AppLocalizations.of(context)!;
  final controller = TextEditingController();
  const minMinutes = 1;
  const maxMinutes =
      720; // 12 h — generous upper bound against fat-finger input
  return showDialog<int>(
    context: context,
    builder: (dialogContext) {
      String? errorText;
      return StatefulBuilder(
        builder: (dialogContext, setState) {
          return AlertDialog(
            backgroundColor: AppColors.sheet,
            title: Text(
              l10n.nowPlayingMinutesDialogTitle,
              style: TextStyle(color: AppColors.onSurface),
            ),
            content: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              autofocus: true,
              style: TextStyle(color: AppColors.onSurface),
              decoration: InputDecoration(
                hintText: l10n.nowPlayingMinutesHint(minMinutes, maxMinutes),
                hintStyle: TextStyle(color: AppColors.ink38),
                errorText: errorText,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.commonCancel),
              ),
              TextButton(
                onPressed: () {
                  final value = int.tryParse(controller.text.trim());
                  if (value == null ||
                      value < minMinutes ||
                      value > maxMinutes) {
                    setState(() {
                      errorText = l10n.nowPlayingMinutesError(
                        minMinutes,
                        maxMinutes,
                      );
                    });
                    return;
                  }
                  Navigator.of(dialogContext).pop(value);
                },
                child: Text(l10n.commonAccept),
              ),
            ],
          );
        },
      );
    },
  );
}

// --- LYRICS BOTTOM SHEET ---
class LyricsBottomSheet extends StatefulWidget {
  final MediaItem mediaItem;
  final AudioPlayerHandler audioHandler;
  final Color dominantColor;

  /// `true` dentro del panel de escritorio: sin el cristal, la altura del
  /// 85 % ni el asa de arrastre del bottom sheet — sólo la cabecera compacta
  /// (traducir) y la letra, ocupando lo que el panel le dé.
  final bool embedded;

  /// Sólo tiene efecto con `embedded`: pinta el botón de expandir al lado
  /// del de traducir, y cambia su ícono entre expandir/contraer.
  final bool expanded;
  final VoidCallback? onToggleExpanded;

  /// Sólo tiene efecto con [expanded]: agranda la letra a su tamaño máximo
  /// legible (`DesktopNowPlayingPanel` reemplaza el resto de la columna
  /// derecha por la carátula girando — ver `_buildCinemaSide`). El botón que
  /// lo prende/apaga vive acá al lado del de contraer letra porque
  /// [onToggleCinemaMode] es null salvo cuando `expanded` es `true`: fuera de
  /// ahí no hay dónde mostrar el modo cine todavía.
  final bool cinemaMode;
  final VoidCallback? onToggleCinemaMode;

  const LyricsBottomSheet({
    super.key,
    required this.mediaItem,
    required this.audioHandler,
    required this.dominantColor,
    this.embedded = false,
    this.expanded = false,
    this.onToggleExpanded,
    this.cinemaMode = false,
    this.onToggleCinemaMode,
  });

  @override
  State<LyricsBottomSheet> createState() => _LyricsBottomSheetState();
}

class _LyricsBottomSheetState extends State<LyricsBottomSheet> with LyricsMixin {
  @override
  MediaItem get lyricsInitialItem => widget.mediaItem;
  @override
  AudioPlayerHandler get lyricsHandler => widget.audioHandler;

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _buildEmbedded(context);
    final media = MediaQuery.of(context);

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      child: Container(
        height: media.size.height * 0.85,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.artTint(widget.dominantColor),
              AppColors.lyricsScrim,
            ],
            stops: const [0.0, 0.6],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: AppColors.ink(0.08),
            width: 0.5,
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.ink30,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 8.0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Letra',
                          style: TextStyle(
                            color: AppColors.onSurface,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          [
                            lyricsItem.title,
                            if ((lyricsItem.artist ?? '').isNotEmpty) lyricsItem.artist!,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.ink54,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      if (isTranslating)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else
                        IconButton(
                          icon: Icon(
                            Icons.translate_rounded,
                            color: showTranslation
                                ? AppTheme.playerAccent
                                : AppColors.ink70,
                          ),
                          onPressed: lyricsText == null
                              ? null
                              : toggleTranslation,
                        ),
                      IconButton(
                        icon: Icon(Icons.close, color: AppColors.ink70),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(color: AppColors.divider, height: 1),
            Expanded(child: _buildLyricsBody(context)),
          ],
        ),
      ),
    );
  }

  /// Tamaño de la línea activa/inactiva. En modo cine, la letra es lo único
  /// grande en pantalla (ver `LyricsBottomSheet.cinemaMode`) — bastante más
  /// que el tamaño normal, pero sin ser tan grande que una línea larga
  /// desborde el ancho de la columna izquierda del panel.
  double get _activeLineFontSize => lyricsLineFontSize(
    widget.cinemaMode ? 42 : 21,
    lyricsScale,
    cinemaMode: widget.cinemaMode,
  );
  double get _inactiveLineFontSize => lyricsLineFontSize(
    widget.cinemaMode ? 32 : 18,
    lyricsScale,
    cinemaMode: widget.cinemaMode,
  );

  Widget _buildLyricsBody(BuildContext context) {
    final isSynced = lyricLines.isNotEmpty;
    lyricsScale = context.select<SettingsProvider, AppTextScale>(
      (s) => s.lyricsTextScale,
    );
    // `AnimatedDefaultTextStyle` reemplaza el estilo heredado del tema, y con
    // él la fuente elegida.
    final fontFamily = context.select<SettingsProvider, String?>(
      (s) => s.appFont.family,
    );
    final colors = resolveLyricsColors(
      context.select<SettingsProvider, Color?>(
        (s) => s.areaColor(ColorArea.lyrics),
      ),
    );
    final sources = mixSources;
    if (sources != null && !lyricsLoading) {
      return MixSplitLyrics(
        sources: sources,
        fetch: fetchMixSideLyrics,
        textColor: colors.plain,
        headerColor: colors.active,
        fontFamily: fontFamily,
        fontSize: lyricsLineFontSize(
          widget.cinemaMode ? 24 : 16,
          lyricsScale,
          cinemaMode: widget.cinemaMode,
        ),
      );
    }
    return lyricsLoading
        ? Center(
            child: CircularProgressIndicator(color: AppTheme.playerAccent),
          )
        : lyricsText == null
        ? Center(
            child: Text(
              AppLocalizations.of(context)!.lyricsUnavailable,
              style: TextStyle(color: AppColors.ink38, fontSize: 16),
            ),
          )
        : NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is UserScrollNotification) {
                userScrolling = true;
                lastScrollTime = DateTime.now();
              }
              return false;
            },
            child: isSynced
                ? ListView.builder(
                    controller: lyricsScroll,
                    itemCount: lyricLines.length,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 20,
                    ),
                    itemBuilder: (context, index) {
                      final line = lyricLines[index];
                      final isActive = index == activeLine;

                      return GestureDetector(
                        key: lyricKeys[index],
                        onTap: () {
                          widget.audioHandler.seek(line.time);
                          setState(() {
                            activeLine = index;
                            userScrolling = false;
                          });
                          scrollToActiveLine(index);
                        },
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: TextStyle(
                            fontFamily: fontFamily,
                            color: isActive ? colors.active : colors.inactive,
                            fontSize: isActive
                                ? _activeLineFontSize
                                : _inactiveLineFontSize,
                            fontWeight: isActive
                                ? FontWeight.bold
                                : FontWeight.w500,
                            height: 1.5,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                buildLineText(index, line, isActive, colors),
                                if (showTranslation &&
                                    translatedLines != null &&
                                    index < translatedLines!.length &&
                                    translatedLines![index].trim().isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      translatedLines![index],
                                      textAlign: TextAlign.left,
                                      style: TextStyle(
                                        color: colors.translation,
                                        fontSize:
                                            (isActive
                                                ? _activeLineFontSize
                                                : _inactiveLineFontSize) -
                                            (widget.cinemaMode ? 8 : 4),
                                        fontStyle: FontStyle.italic,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
                    child: showTranslation && translatedLines != null
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: List.generate(
                              lyricsText!.split('\n').length,
                              (index) {
                                final plainLines = lyricsText!.split('\n');
                                final original = plainLines[index];
                                final translation =
                                    index < translatedLines!.length
                                    ? translatedLines![index]
                                    : '';
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        original,
                                        style: TextStyle(
                                          color: colors.plain,
                                          fontSize: _inactiveLineFontSize,
                                          height: 1.6,
                                        ),
                                      ),
                                      if (translation.trim().isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 2,
                                          ),
                                          child: Text(
                                            translation,
                                            style: TextStyle(
                                              color: colors.translation,
                                              fontSize:
                                                  _inactiveLineFontSize -
                                                  (widget.cinemaMode ? 8 : 4),
                                              fontStyle: FontStyle.italic,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          )
                        : Text(
                            lyricsText!,
                            style: TextStyle(
                              color: colors.plain,
                              fontSize: _inactiveLineFontSize,
                              height: 1.6,
                            ),
                          ),
                  ),
          );
  }

  Widget _buildEmbedded(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  [
                    lyricsItem.title,
                    if ((lyricsItem.artist ?? '').isNotEmpty) lyricsItem.artist!,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.ink54, fontSize: 12),
                ),
              ),
              if (isTranslating)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                IconButton(
                  iconSize: 20,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.translate_rounded,
                    color: showTranslation
                        ? AppTheme.playerAccent
                        : AppColors.ink70,
                  ),
                  onPressed: lyricsText == null ? null : toggleTranslation,
                ),
              if (widget.expanded && widget.onToggleCinemaMode != null)
                IconButton(
                  iconSize: 20,
                  visualDensity: VisualDensity.compact,
                  tooltip: widget.cinemaMode
                      ? AppLocalizations.of(context)!.desktopExitCinemaMode
                      : AppLocalizations.of(context)!.desktopEnterCinemaMode,
                  icon: Icon(
                    widget.cinemaMode
                        ? Icons.theaters_rounded
                        : Icons.theaters_outlined,
                    color: widget.cinemaMode
                        ? AppTheme.playerAccent
                        : AppColors.ink70,
                  ),
                  onPressed: () => widget.onToggleCinemaMode!(),
                ),
              if (widget.onToggleExpanded != null)
                IconButton(
                  iconSize: 20,
                  visualDensity: VisualDensity.compact,
                  tooltip: widget.expanded
                      ? AppLocalizations.of(context)!.desktopCollapseLyrics
                      : AppLocalizations.of(context)!.desktopExpandLyrics,
                  icon: Icon(
                    widget.expanded
                        ? Icons.close_fullscreen_rounded
                        : Icons.open_in_full_rounded,
                    color: AppColors.ink70,
                  ),
                  onPressed: widget.onToggleExpanded,
                ),
            ],
          ),
        ),
        Divider(color: AppColors.divider, height: 1),
        Expanded(child: _buildLyricsBody(context)),
      ],
    );
  }
}

// --- QUEUE / COLA BOTTOM SHEET ---
class QueueBottomSheet extends StatefulWidget {
  final AudioPlayerHandler audioHandler;

  final bool embedded;

  const QueueBottomSheet({
    super.key,
    required this.audioHandler,
    this.embedded = false,
  });

  @override
  State<QueueBottomSheet> createState() => _QueueBottomSheetState();
}

class _QueueBottomSheetState extends State<QueueBottomSheet> {
  // Alto real de cada fila: ListTile de dos líneas (título + subtítulo) sin
  // `dense`, que es exactamente lo que arma el itemBuilder de abajo — mismo
  // valor que usa Flutter internamente para ese caso.
  static const double _rowExtent = 72.0;

  final ScrollController lyricsScroll = ScrollController();
  bool _didInitialScroll = false;

  // Id of the song heard during an overlap (null outside one): the "now
  // playing" row follows it. Rebuilds only when the displayed song changes.
  String? _overlapShownId;

  @override
  void initState() {
    super.initState();
    widget.audioHandler.overlapView.addListener(_onOverlap);
  }

  void _onOverlap() {
    final real = widget.audioHandler.mediaItem.value;
    final view = widget.audioHandler.overlapView.value;
    final id = (real == null || view == null) ? null : displayedMediaItem(real, view).id;
    if (id == _overlapShownId || !mounted) return;
    setState(() => _overlapShownId = id);
  }

  @override
  void dispose() {
    widget.audioHandler.overlapView.removeListener(_onOverlap);
    lyricsScroll.dispose();
    super.dispose();
  }

  String _formatDuration(Duration? d) {
    if (d == null) return '0:00';
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  /// Al abrir la cola, la lleva a la posición de la canción que está sonando
  /// en vez de arrancar siempre desde el principio de la playlist — sólo una
  /// vez por apertura del sheet (`_didInitialScroll`), no en cada rebuild que
  /// dispara el propio stream de la cola.
  void _scrollToCurrentIfNeeded(List<MediaItem> list, MediaItem? currentItem) {
    if (_didInitialScroll || currentItem == null) return;
    final index = list.indexWhere((item) => item.id == currentItem.id);
    if (index <= 0) {
      _didInitialScroll = true;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !lyricsScroll.hasClients) return;
      _didInitialScroll = true;
      final viewport = lyricsScroll.position.viewportDimension;
      final target = (index * _rowExtent - viewport / 2 + _rowExtent / 2)
          .clamp(0.0, lyricsScroll.position.maxScrollExtent);
      lyricsScroll.jumpTo(target);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _buildQueueList(context);
    final media = MediaQuery.of(context);
    final l10n = AppLocalizations.of(context)!;

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      child: Container(
        height: media.size.height * 0.85,
        decoration: BoxDecoration(
          color: AppColors.queueScrim,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: AppColors.ink(0.08),
            width: 0.5,
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.ink30,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 8.0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n.queueTitle,
                    style: TextStyle(
                      color: AppColors.onSurface,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: AppColors.ink70),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Divider(color: AppColors.divider, height: 1),
            Expanded(child: _buildQueueList(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildQueueList(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return StreamBuilder<List<MediaItem>>(
      stream: widget.audioHandler.queue,
      builder: (context, queueSnapshot) {
        final list = queueSnapshot.data ?? [];
        if (list.isEmpty) {
          return Center(
            child: Text(
              l10n.queueEmpty,
              style: TextStyle(color: AppColors.ink38, fontSize: 16),
            ),
          );
        }

        return StreamBuilder<MediaItem?>(
          stream: widget.audioHandler.mediaItem,
          builder: (context, mediaSnapshot) {
            final currentItem = mediaSnapshot.data;
            _scrollToCurrentIfNeeded(list, currentItem);

            final editable = !widget.audioHandler.isStreamQueueActive;
            return ReorderableListView.builder(
              scrollController: lyricsScroll,
              itemCount: list.length,
              onReorder: (oldIndex, newIndex) {
                widget.audioHandler.moveQueueItem(oldIndex, newIndex);
              },
              // Cada fila ya trae su propio asa (`ReorderableDragStartListener`
              // abajo); en escritorio el asa por defecto se sumaba a esa y se
              // veían dos.
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.symmetric(vertical: 12),
              itemBuilder: (context, index) {
                final item = list[index];
                final isPlaying = (_overlapShownId ?? currentItem?.id) == item.id;

                return Dismissible(
                  key: ValueKey('dismiss_${item.id}'),
                  direction: editable ? DismissDirection.endToStart : DismissDirection.none,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20.0),
                    color: Colors.redAccent.withValues(alpha: 0.8),
                    child: Icon(Icons.delete, color: Colors.white),
                  ),
                  onDismissed: (_) {
                    widget.audioHandler.removeQueueItem(item);
                  },
                  child: Material(
                    key: ValueKey('tile_${item.id}'),
                    color: isPlaying
                        ? AppColors.ink(0.06)
                        : Colors.transparent,
                    child: ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: _buildThumbnail(item),
                      ),
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isPlaying
                              ? AppTheme.playerAccent
                              : AppColors.onSurface,
                          fontWeight: isPlaying
                              ? FontWeight.bold
                              : FontWeight.normal,
                          fontSize: 15,
                        ),
                      ),
                      subtitle: Text(
                        '${item.artist ?? l10n.commonUnknownArtist} • ${_formatDuration(item.duration)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isPlaying
                              ? AppTheme.playerAccent.withValues(alpha: 0.7)
                              : AppColors.ink38,
                          fontSize: 13,
                        ),
                      ),
                      trailing: editable
                          ? ReorderableDragStartListener(
                              index: index,
                              child: Padding(
                                padding: EdgeInsets.all(8.0),
                                child: Icon(Icons.drag_handle, color: AppColors.ink38),
                              ),
                            )
                          : null,
                      onTap: () {
                        widget.audioHandler.playFromMediaId(item.id);
                      },
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildThumbnail(MediaItem item) {
    final artPath = item.extras?['artPath'] as String? ?? '';
    return SmartAlbumArt(
      artPath: artPath,
      artUrl: remoteArtUrlFor(artPath, item.artUri),
      title: item.title,
      size: 48,
    );
  }
}

/// Seek bar con onda: la carga en segundo plano (Android y Windows, pistas
/// locales) y mientras tanto, o si falla, queda el Slider. Recibe el stream de
/// posición y el seek en vez del handler para poder probarlo sin audio real.
class WaveformSeekSection extends StatelessWidget {
  final MediaItem mediaItem;
  final Stream<Duration> positionStream;
  final ValueChanged<Duration> onSeek;
  final bool inline;

  /// Escritorio: onda más baja y con menos barras.
  final bool compact;

  /// `null` usa el acento de reproducción del tema.
  final Color? activeColor;

  /// Inyectable en tests; por defecto el repositorio de la plataforma.
  final Future<Uint8List?> Function(String songId, String path)? loadPeaks;

  const WaveformSeekSection({
    super.key,
    required this.mediaItem,
    required this.positionStream,
    required this.onSeek,
    this.inline = false,
    this.compact = false,
    this.activeColor,
    this.loadPeaks,
  });

  @override
  Widget build(BuildContext context) => WaveformPeaks(
        mediaItem: mediaItem,
        loadPeaks: loadPeaks,
        builder: (context, peaks) => StreamBuilder<Duration>(
          stream: positionStream,
          builder: (context, posSnapshot) => SeekBar(
            inline: inline,
            compact: compact,
            position: posSnapshot.data ?? Duration.zero,
            duration: mediaItem.duration ?? Duration.zero,
            peaks: peaks,
            activeColor: activeColor,
            onChangeEnd: onSeek,
          ),
        ),
      );
}

/// Los picos de la onda de [mediaItem] para dibujarla como se quiera; null
/// mientras se calculan, si es streaming o si no se pueden sacar.
class WaveformPeaks extends StatefulWidget {
  final MediaItem mediaItem;
  final Widget Function(BuildContext context, Uint8List? peaks) builder;
  final Future<Uint8List?> Function(String songId, String path)? loadPeaks;

  const WaveformPeaks({super.key, required this.mediaItem, required this.builder, this.loadPeaks});

  @override
  State<WaveformPeaks> createState() => _WaveformPeaksState();
}

class _WaveformPeaksState extends State<WaveformPeaks> {
  Uint8List? _peaks;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant WaveformPeaks old) {
    super.didUpdateWidget(old);
    if (old.mediaItem.id != widget.mediaItem.id) {
      _peaks = null;
      _load();
    }
  }

  Future<void> _load() async {
    final item = widget.mediaItem;
    final path = item.extras?['filePath'] as String? ?? '';
    final isStream = item.extras?['isStream'] == true;
    if (isStream || path.isEmpty) return;
    final loader = widget.loadPeaks ?? defaultWaveformRepository()?.load;
    if (loader == null) return;
    Uint8List? peaks;
    try {
      peaks = await loader(item.id, path);
    } catch (_) {
      return;
    }
    if (!mounted || widget.mediaItem.id != item.id || peaks == null) return;
    setState(() => _peaks = peaks);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _peaks);
}

// --- SEEK BAR ---
// Collapsed from a WaveformSeekBar (D7, Stage 5 prune): AudioAnalysisService
// never did real waveform extraction (it derived fake bar heights from
// filePath.hashCode, falling back to a raw Random() on failure — see
// CLAUDE.md), and it depended on `File(path)`, which can't read a SAF
// content:// uri anyway. Deleted rather than fixed — a decorative feature
// that was never doing what it looked like it did.
class SeekBar extends StatefulWidget {
  final Duration position;
  final Duration duration;
  final ValueChanged<Duration> onChangeEnd;

  /// `true` en la barra inferior de escritorio: los tiempos van a los lados
  /// del slider, en una sola fila, en vez de debajo.
  final bool inline;

  /// Onda ya cargada; si es null se muestra el Slider de siempre.
  final Uint8List? peaks;

  /// Onda baja y de barras más anchas (escritorio).
  final bool compact;

  /// `null` usa el acento de reproducción del tema.
  final Color? activeColor;

  const SeekBar({
    super.key,
    required this.position,
    required this.duration,
    required this.onChangeEnd,
    this.inline = false,
    this.peaks,
    this.compact = false,
    this.activeColor,
  });

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? _dragValue;

  Color get _activeColor => widget.activeColor ?? AppTheme.playerAccent;

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final maxMs = widget.duration.inMilliseconds.toDouble();
    final hasDuration = maxMs > 0;
    final value = (_dragValue ?? widget.position.inMilliseconds.toDouble())
        .clamp(0.0, hasDuration ? maxMs : 1.0);

    final peaks = widget.peaks;
    final l10n = AppLocalizations.of(context)!;
    final Widget slider = (peaks != null && peaks.isNotEmpty && hasDuration)
        ? WaveformSeekBar(
            peaks: peaks,
            position: widget.position,
            duration: widget.duration,
            onSeek: widget.onChangeEnd,
            height: widget.compact ? 32 : 48,
            horizontalInset: widget.inline ? 0 : 24,
            minBarSlot: widget.compact ? 5 : 4,
            onScrub: (d) => setState(
              () => _dragValue = d?.inMilliseconds.toDouble(),
            ),
            activeColor: _activeColor,
            inactiveColor: AppColors.ink24,
            semanticsLabel: l10n.nowPlayingSeekLabel,
            semanticsValue: l10n.nowPlayingSeekValue(
              _formatDuration(widget.position),
              _formatDuration(widget.duration),
            ),
          )
        : _buildSlider(context, maxMs, hasDuration, value);
    final timeStyle = TextStyle(color: AppColors.ink54, fontSize: 12);
    // Mientras se arrastra, el tiempo de la izquierda sigue al pulgar — si
    // no, la barra en línea (donde el número está pegado al slider) parece
    // no reaccionar hasta soltar.
    final shownPosition = _dragValue == null
        ? widget.position
        : Duration(milliseconds: _dragValue!.toInt());

    if (widget.inline) {
      // Ancho de los tiempos a escala, o se partirían en dos líneas.
      final timeWidth = MediaQuery.textScalerOf(context).scale(40);
      return Row(
        children: [
          SizedBox(
            width: timeWidth,
            child: Text(
              _formatDuration(shownPosition),
              textAlign: TextAlign.right,
              style: timeStyle,
            ),
          ),
          Expanded(child: slider),
          SizedBox(
            width: timeWidth,
            child: Text(_formatDuration(widget.duration), style: timeStyle),
          ),
        ],
      );
    }

    return Column(
      children: [
        slider,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_formatDuration(shownPosition), style: timeStyle),
              Text(_formatDuration(widget.duration), style: timeStyle),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSlider(
    BuildContext context,
    double maxMs,
    bool hasDuration,
    double value,
  ) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
        activeTrackColor: _activeColor,
        inactiveTrackColor: AppColors.ink10,
        thumbColor: _activeColor,
      ),
      child: Slider(
        min: 0,
        max: hasDuration ? maxMs : 1,
        value: hasDuration ? value : 0,
        onChanged: hasDuration ? (v) => setState(() => _dragValue = v) : null,
        onChangeEnd: hasDuration
            ? (v) {
                widget.onChangeEnd(Duration(milliseconds: v.toInt()));
                setState(() => _dragValue = null);
              }
            : null,
      ),
    );
  }
}

// --- SMART ALBUM ART (DYNAMIC ASPECT CROP) ---
class SmartAlbumArt extends StatefulWidget {
  final String artPath;

  /// Carátula remota (stream) cuando no hay archivo local; nunca se persiste.
  final String? artUrl;
  final String title;
  final double size;

  const SmartAlbumArt({
    super.key,
    required this.artPath,
    this.artUrl,
    required this.title,
    required this.size,
  });

  @override
  State<SmartAlbumArt> createState() => _SmartAlbumArtState();
}

class _SmartAlbumArtState extends State<SmartAlbumArt> {
  // Consistent policy with song_tile/home_screen/mini_player: always a centered
  // square crop via BoxFit.cover. No per-image aspect-ratio branching needed.
  late bool _hasError = _isMissing(widget.artPath, widget.artUrl);

  static bool _isMissing(String path, String? url) =>
      url != null && path.isEmpty ? false : path.isEmpty || !File(path).existsSync();

  @override
  void didUpdateWidget(covariant SmartAlbumArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artPath != widget.artPath || oldWidget.artUrl != widget.artUrl) {
      setState(() {
        _hasError = _isMissing(widget.artPath, widget.artUrl);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return _buildPlaceholder();
    }

    // Sin límite de decodificación, Image.file decodifica la carátula a su
    // resolución original (puede ser varios cientos de KB de un thumbnail de
    // YouTube o un embed de ID3) para mostrarla en un cuadro de `size` — ese
    // decode de más era parte del atasco al abrir esta pantalla desde el mini
    // player. Pedirle al decoder el tamaño real de destino, en píxeles
    // físicos, evita el trabajo sobrante.
    //
    // **SÓLO `cacheHeight`, nunca las dos a la vez.** Con `cacheWidth` Y
    // `cacheHeight`, `instantiateImageCodec` redimensiona a exactamente esas
    // dimensiones **ignorando la relación de aspecto**: una miniatura 16:9
    // quedaba aplastada a un cuadrado, así que `BoxFit.cover` ya no tenía
    // nada que recortar y las franjas negras que traen incrustadas muchas
    // miniaturas de YouTube (una carátula cuadrada centrada sobre un lienzo
    // 16:9) se quedaban a la vista como barras a los lados. Fijando sólo el
    // alto, el decoder conserva la proporción, el ancho queda mayor que el
    // cuadro y `BoxFit.cover` recorta los bordes — que es justo lo que hace
    // que en la lista (`song_tile`, sin límites de decode) siempre se vieran
    // bien y sólo aquí no.
    final cacheSize = (widget.size * MediaQuery.of(context).devicePixelRatio)
        .round();
    final url = widget.artUrl;
    if (widget.artPath.isEmpty && url != null) {
      return Image.network(
        url,
        key: ValueKey(url),
        fit: BoxFit.cover,
        width: widget.size,
        height: widget.size,
        cacheHeight: cacheSize,
        errorBuilder: (_, __, ___) => _buildPlaceholder(),
      );
    }
    return Image.file(
      File(widget.artPath),
      fit: BoxFit.cover,
      width: widget.size,
      height: widget.size,
      cacheHeight: cacheSize,
      errorBuilder: (_, __, ___) => _buildPlaceholder(),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        gradient: AppTheme.gradientForTitle(widget.title),
      ),
      child: Icon(
        Icons.music_note,
        color: Colors.white70,
        size: widget.size * 0.5,
      ),
    );
  }
}

class ArtistLink extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback? onTap;
  final double fontSize;

  const ArtistLink({
    super.key,
    required this.label,
    required this.busy,
    required this.onTap,
    this.fontSize = 16,
  });

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: TextStyle(color: onTap == null ? AppColors.grey(400) : AppColors.grey(300), fontSize: fontSize),
    );
    if (onTap == null) return text;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: text),
            const SizedBox(width: 2),
            busy
                ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(Icons.chevron_right, size: 18, color: AppColors.grey(500)),
          ],
        ),
      ),
    );
  }
}
