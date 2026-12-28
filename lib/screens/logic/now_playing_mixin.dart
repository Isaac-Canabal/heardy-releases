import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import '../../services/audio_effects_service.dart';
import '../equalizer_screen.dart';
import '../../services/audio_player_handler.dart';
import '../../services/cover_color.dart';
import '../../services/playback_speed_logic.dart';
import '../../widgets/add_current_track.dart';
import '../../providers/settings_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/playback_options_sheet.dart';
import '../now_playing_screen.dart';
import '../../l10n/app_localizations.dart';
import '../../services/open_artist_profile.dart';
import '../../theme/app_colors.dart';

/// Las acciones del reproductor sin su aspecto: opciones (aleatorio, repetir,
/// velocidad, ecualizador, temporizador), letra, cola, artista y añadir a una
/// playlist. El estado se lee de `AudioPlayerHandler`.
mixin NowPlayingMixin<W extends StatefulWidget> on State<W> {
  MediaItem? currentMediaItem;
  Color? coverAccent;

  Color get dominantColor =>
      context.read<SettingsProvider>().dynamicNowPlayingColor
          ? (coverAccent ?? AppTheme.primary)
          : AppTheme.primary;

  bool openingArtist = false;

  Future<void> openArtist(String credits) {
    if (openingArtist) return Future.value();
    return openArtistProfile(
      context,
      credits,
      isMounted: () => mounted,
      setBusy: (busy) => setState(() => openingArtist = busy),
    );
  }

  Future<void> addCurrentToPlaylist(MediaItem item) =>
      addCurrentTrackToPlaylist(context, item, isMounted: () => mounted);

  /// Se llama en `build` con lo que suena: al cambiar de canción calcula el
  /// [dominantColor] de su carátula.
  void trackCover(MediaItem item) {
    if (currentMediaItem?.id == item.id) return;
    currentMediaItem = item;
    WidgetsBinding.instance.addPostFrameCallback((_) => updatePalette(item));
  }

  void updatePalette(MediaItem? item) async {
    if (item == null) return;
    final artPath = item.extras?['artPath'] as String? ?? '';
    // El slide-up del mini player a esta pantalla tarda ~300ms (ver
    // _openNowPlaying en mini_player.dart); si la extracción de paleta
    // arranca en el primer frame (el post-frame callback que llama a este
    // método dispara casi al instante), su trabajo de CPU compite con esos
    // mismos frames animados y se sentía como un tranco/atasco al expandir.
    // Esperar a que la transición termine antes de decodificar evita el
    // solapamiento.
    await Future.delayed(const Duration(milliseconds: 320));
    if (!mounted) return;
    final color = await coverAccentColor(artPath);
    if (mounted) setState(() => coverAccent = color);
  }

  String repeatModeLabel(BuildContext context, AudioServiceRepeatMode mode) {
    final l10n = AppLocalizations.of(context)!;
    switch (mode) {
      case AudioServiceRepeatMode.one:
        return l10n.nowPlayingRepeatOneLabel;
      case AudioServiceRepeatMode.all:
        return l10n.nowPlayingRepeatAllLabel;
      default:
        return l10n.nowPlayingOffLabel;
    }
  }

  String formatRemaining(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  void showPlayerOptions(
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StreamBuilder<PlaybackState>(
                stream: audioHandler.playbackState,
                builder: (context, snapshot) {
                  final state = snapshot.data;
                  final isShuffle =
                      state?.shuffleMode == AudioServiceShuffleMode.all;
                  final repeatMode =
                      state?.repeatMode ?? AudioServiceRepeatMode.none;
                  final isRepeatActive =
                      repeatMode != AudioServiceRepeatMode.none;

                  return Column(
                    children: [
                      ListTile(
                        leading: Icon(
                          Icons.shuffle,
                          color: isShuffle
                              ? AppTheme.playerAccent
                              : AppColors.ink54,
                        ),
                        title: Text(
                          l10n.nowPlayingShuffleTitle,
                          style: TextStyle(color: AppColors.onSurface),
                        ),
                        trailing: Text(
                          isShuffle
                              ? l10n.nowPlayingOnLabel
                              : l10n.nowPlayingOffLabel,
                          style: TextStyle(
                            color: isShuffle
                                ? AppTheme.playerAccent
                                : AppColors.ink38,
                          ),
                        ),
                        onTap: () {
                          audioHandler.setShuffleMode(
                            isShuffle
                                ? AudioServiceShuffleMode.none
                                : AudioServiceShuffleMode.all,
                          );
                        },
                      ),
                      ListTile(
                        leading: Icon(
                          repeatMode == AudioServiceRepeatMode.one
                              ? Icons.repeat_one
                              : Icons.repeat,
                          color: isRepeatActive
                              ? AppTheme.playerAccent
                              : AppColors.ink54,
                        ),
                        title: Text(
                          l10n.nowPlayingRepeatTitle,
                          style: TextStyle(color: AppColors.onSurface),
                        ),
                        trailing: Text(
                          repeatModeLabel(context, repeatMode),
                          style: TextStyle(
                            color: isRepeatActive
                                ? AppTheme.playerAccent
                                : AppColors.ink38,
                          ),
                        ),
                        onTap: () {
                          final next = switch (repeatMode) {
                            AudioServiceRepeatMode.none =>
                              AudioServiceRepeatMode.all,
                            AudioServiceRepeatMode.all =>
                              AudioServiceRepeatMode.one,
                            _ => AudioServiceRepeatMode.none,
                          };
                          audioHandler.setRepeatMode(next);
                        },
                      ),
                    ],
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.repeat_one, color: AppColors.ink54),
                title: Text(
                  l10n.repeatCountTitle,
                  style: TextStyle(color: AppColors.onSurface),
                ),
                subtitle: ValueListenableBuilder<int>(
                  valueListenable: audioHandler.repeatRemaining,
                  builder: (context, remaining, _) => Text(
                    remaining > 0
                        ? l10n.repeatCountRemaining(remaining)
                        : l10n.repeatCountBody,
                    style: TextStyle(
                      color: remaining > 0
                          ? AppTheme.playerAccent
                          : AppColors.ink38,
                    ),
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  showRepeatCountSheet(this.context, audioHandler);
                },
              ),
              ListTile(
                leading: Icon(Icons.speed, color: AppColors.ink54),
                title: Text(
                  l10n.playbackSpeedTitle,
                  style: TextStyle(color: AppColors.onSurface),
                ),
                trailing: StreamBuilder<double>(
                  stream: audioHandler.player.speedStream,
                  initialData: audioHandler.player.speed,
                  builder: (context, snap) => Text(
                    playbackRateLabel(snap.data ?? 1.0),
                    style: TextStyle(color: AppColors.ink54),
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  showPlaybackSpeedSheet(this.context, audioHandler);
                },
              ),
              ListTile(
                key: const Key('now_playing_equalizer'),
                leading: Icon(Icons.equalizer, color: AppColors.ink54),
                title: Text(
                  l10n.equalizerTitle,
                  style: TextStyle(color: AppColors.onSurface),
                ),
                trailing: Consumer<AudioEffectsService>(
                  builder: (context, fx, _) => Text(
                    fx.equalizerEnabled
                        ? l10n.nowPlayingOnLabel
                        : l10n.nowPlayingOffLabel,
                    style: TextStyle(
                      color: fx.equalizerEnabled
                          ? AppTheme.playerAccent
                          : AppColors.ink38,
                    ),
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(this.context).push(
                    MaterialPageRoute(builder: (_) => const EqualizerScreen()),
                  );
                },
              ),
              Divider(color: AppColors.ink24, height: 1),
              ValueListenableBuilder<int?>(
                valueListenable: audioHandler.sleepTracksRemaining,
                builder: (context, tracksLeft, _) {
                  if (tracksLeft == null) return const SizedBox.shrink();
                  return ListTile(
                    leading: Icon(
                      Icons.bedtime,
                      color: AppTheme.playerAccent,
                    ),
                    title: Text(
                      l10n.nowPlayingSleepTimerTitle,
                      style: TextStyle(color: AppColors.onSurface),
                    ),
                    subtitle: Text(
                      l10n.sleepTracksRemaining(tracksLeft),
                      style: TextStyle(color: AppColors.ink54),
                    ),
                    trailing: TextButton(
                      onPressed: () => audioHandler.cancelSleepTimer(),
                      child: Text(l10n.commonCancel),
                    ),
                  );
                },
              ),
              StreamBuilder<Duration?>(
                stream: audioHandler.sleepTimerStream,
                initialData: audioHandler.sleepTimerRemainingNow,
                builder: (context, snapshot) {
                  final remaining = snapshot.data;
                  if (audioHandler.sleepTracksRemaining.value != null) {
                    return const SizedBox.shrink();
                  }
                  if (remaining != null) {
                    return ListTile(
                      leading: Icon(
                        Icons.bedtime,
                        color: AppTheme.playerAccent,
                      ),
                      title: Text(
                        l10n.nowPlayingSleepTimerTitle,
                        style: TextStyle(color: AppColors.onSurface),
                      ),
                      subtitle: Text(
                        l10n.nowPlayingSleepTimerRemaining(
                          formatRemaining(remaining),
                        ),
                        style: TextStyle(color: AppColors.ink54),
                      ),
                      trailing: TextButton(
                        onPressed: () => audioHandler.cancelSleepTimer(),
                        child: Text(l10n.commonCancel),
                      ),
                    );
                  }
                  return ListTile(
                    leading: Icon(
                      Icons.bedtime_outlined,
                      color: AppColors.ink54,
                    ),
                    title: Text(
                      l10n.nowPlayingSleepTimerTitle,
                      style: TextStyle(color: AppColors.onSurface),
                    ),
                    subtitle: Text(
                      l10n.nowPlayingSleepTimerBody,
                      style: TextStyle(color: AppColors.ink38),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      // Use the screen's own stable context, not this
                      // StreamBuilder's — it belongs to the options sheet
                      // we're popping, and by the time the custom-minutes
                      // dialog chains off of it later it's already disposed.
                      showSleepTimerPicker(this.context, audioHandler);
                    },
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void showLyricsSheet(
    BuildContext context,
    AudioPlayerHandler audioHandler,
    MediaItem mediaItem,
    Color dominantColor,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return LyricsBottomSheet(
          mediaItem: mediaItem,
          audioHandler: audioHandler,
          dominantColor: dominantColor,
        );
      },
    );
  }

  void showQueueSheet(
    BuildContext context,
    AudioPlayerHandler audioHandler,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return QueueBottomSheet(audioHandler: audioHandler);
      },
    );
  }
}
