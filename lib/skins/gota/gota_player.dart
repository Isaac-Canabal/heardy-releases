import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../screens/equalizer_screen.dart';
import '../../screens/logic/now_playing_mixin.dart';
import '../../screens/now_playing_route.dart';
import '../../screens/now_playing_screen.dart' show showSleepTimerPicker;
import '../../services/audio_effects_service.dart';
import '../../services/audio_player_handler.dart';
import '../../services/explore_logic.dart';
import '../../services/overlap_view.dart';
import '../../services/playback_speed_logic.dart';
import '../../services/stream_queue_logic.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/overlap_cover_stack.dart';
import '../../widgets/playback_options_sheet.dart';
import '../skin_page.dart';
import 'gota_guides.dart';
import 'gota_icons.dart';
import 'gota_palette.dart';
import 'gota_strings.dart';
import 'gota_tide.dart';
import 'gota_widgets.dart';

/// Reconstruye con la canción que se oye (durante una transición, la que más
/// suena).
class GotaNowPlaying extends StatelessWidget {
  final Widget Function(BuildContext context, MediaItem? item) builder;
  const GotaNowPlaying({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    return StreamBuilder<MediaItem?>(
      stream: handler.mediaItem,
      initialData: handler.mediaItem.value,
      builder: (context, snapshot) => ValueListenableBuilder<OverlapView?>(
        valueListenable: handler.overlapView,
        builder: (context, view, _) {
          final item = snapshot.data;
          return builder(context, item == null ? null : displayedMediaItem(item, view));
        },
      ),
    );
  }
}

class GotaPlayingBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, bool playing) builder;
  const GotaPlayingBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    return StreamBuilder<bool>(
      stream: handler.playbackState.map((s) => s.playing).distinct(),
      initialData: handler.playbackState.value.playing,
      builder: (context, snapshot) => builder(context, snapshot.data ?? false),
    );
  }
}

void openGotaPlayer(BuildContext context) {
  final shell = SkinShellScope.maybeOf(context);
  shell == null ? Navigator.of(context).push(nowPlayingRoute()) : shell.openNowPlaying();
}

void gotaTogglePlay(AudioPlayerHandler handler) =>
    handler.playbackState.value.playing ? handler.pause() : handler.play();

class GotaPlayButton extends StatelessWidget {
  final double size;
  const GotaPlayButton({super.key, this.size = 76});

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    return GotaPlayingBuilder(
      builder: (context, playing) => GotaRound(
        playing ? GotaIcons.pause : GotaIcons.play,
        label: (playing ? GotaStrings.pause : GotaStrings.play).of(context),
        onTap: () => gotaTogglePlay(context.read<AudioPlayerHandler>()),
        fill: tones.accent,
        color: tones.onAccent,
        size: size,
        iconSize: size * .45,
      ),
    );
  }
}

class GotaShuffleButton extends StatelessWidget {
  final Color color;
  final Color onColor;
  const GotaShuffleButton({super.key, required this.color, required this.onColor});

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    return StreamBuilder<bool>(
      stream: handler.playbackState.map((s) => s.shuffleMode == AudioServiceShuffleMode.all).distinct(),
      initialData: handler.playbackState.value.shuffleMode == AudioServiceShuffleMode.all,
      builder: (context, snapshot) {
        final on = snapshot.data ?? false;
        return Semantics(
          toggled: on,
          child: GotaRound(
            GotaIcons.shuffle,
            label: AppLocalizations.of(context)!.nowPlayingShuffleTitle,
            outline: false,
            fill: on ? color : null,
            color: on ? onColor : color,
            onTap: () =>
                handler.setShuffleMode(on ? AudioServiceShuffleMode.none : AudioServiceShuffleMode.all),
          ),
        );
      },
    );
  }
}

/// El reproductor: la misma pantalla dos veces, seca y mojada. El nivel de la
/// tinta es la posición y recorta la segunda.
class GotaPlayerScreen extends StatefulWidget {
  const GotaPlayerScreen({super.key});

  @override
  State<GotaPlayerScreen> createState() => _GotaPlayerScreenState();
}

class _GotaPlayerScreenState extends State<GotaPlayerScreen>
    with SingleTickerProviderStateMixin, GotaTideState, NowPlayingMixin {
  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    return GotaStatusBar(
      onDark: tones.isNight,
      child: Scaffold(
        backgroundColor: tones.paper,
        body: GotaNowPlaying(builder: (context, item) {
          if (item == null) {
            return SafeArea(
              child: Column(children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: GotaRound(GotaIcons.down,
                        outline: false,
                        label: GotaStrings.close.of(context),
                        onTap: () => Navigator.of(context).maybePop()),
                  ),
                ),
                Expanded(child: Center(child: SingleChildScrollView(child: GotaEmpty(title: l10n.nowPlayingNoMusic)))),
              ]),
            );
          }
          trackCover(item);
          return LayoutBuilder(builder: (context, box) => _body(context, item, box.biggest, tones, l10n));
        }),
      ),
    );
  }

  Widget _body(BuildContext context, MediaItem item, Size size, GotaTones tones, AppLocalizations l10n) {
    final padding = MediaQuery.paddingOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final handler = context.read<AudioPlayerHandler>();
    final short = size.height - padding.vertical < 700;
    final controls = 16 + scaler.scale(15) * 1.25 + 44 + 6 + 76 + (short ? 12 : 28) + padding.bottom;
    final bottom = size.height - controls;
    final header = padding.top + 64;
    final top = math.min(header + 62, bottom - 60);

    Widget sheetOfPaper({required bool wet}) => _Sheet(
          item: item,
          wet: wet,
          tones: tones,
          size: size,
          header: header,
          bottom: bottom,
          rise: bottom - top,
          openingArtist: openingArtist,
          onArtist: wet || item.artist == null || item.artist!.isEmpty ? null : () => openArtist(item.artist!),
        );

    return GestureDetector(
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) > 500) Navigator.of(context).maybePop();
      },
      child: Stack(
        children: [
          Positioned.fill(child: RepaintBoundary(child: sheetOfPaper(wet: false))),
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: ExcludeFocus(
                  child: ClipPath(
                    clipper: GotaWetClipper(tide, bottom: bottom, top: top),
                    child: RepaintBoundary(child: sheetOfPaper(wet: true)),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: GuideTarget(
              GotaGuideTargets.tide,
              child: GotaFloatZone(
                tide: tide,
                bottom: bottom,
                top: top,
                inkWidth: size.width,
                center: size.width * .765,
                zoneLeft: size.width * .64,
                characterWidth: short ? 104 : 124,
                zoneTop: header,
                zoneBottom: controls + 4,
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            top: padding.top + 8,
            child: Row(
              children: [
                GotaRound(GotaIcons.down,
                    outline: false,
                    label: GotaStrings.close.of(context),
                    onTap: () => Navigator.of(context).maybePop()),
                const Spacer(),
                if (nowPlayingAddAction(item) != NowPlayingAddAction.none)
                  GotaRound(GotaIcons.playlistAdd,
                      outline: false, label: l10n.nowPlayingAddTooltip, onTap: () => addCurrentToPlaylist(item)),
                GuideTarget(
                  GuideTargetId.lyrics,
                  child: GotaRound(GotaIcons.lyrics,
                      outline: false,
                      label: l10n.nowPlayingLyricsButton,
                      onTap: () => showLyricsSheet(context, handler, item, dominantColor)),
                ),
                GotaRound(GotaIcons.dots,
                    outline: false,
                    label: GotaStrings.more.of(context),
                    onTap: () => showGotaPlayerOptions(context, handler)),
              ],
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 0,
            height: controls,
            child: Column(
              children: [
                const SizedBox(height: 16),
                GuideTarget(
                  GotaGuideTargets.precise,
                  child: GotaSeekBar(tide: tide, color: Colors.white, thumb: tones.accent),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GotaShuffleButton(color: Colors.white, onColor: tones.ink),
                    GotaRound(GotaIcons.previous,
                        outline: false,
                        iconSize: 32,
                        color: Colors.white,
                        label: GotaStrings.previous.of(context),
                        onTap: handler.skipToPrevious),
                    const GotaPlayButton(),
                    GotaRound(GotaIcons.next,
                        outline: false,
                        iconSize: 32,
                        color: Colors.white,
                        label: GotaStrings.next.of(context),
                        onTap: handler.skipToNext),
                    GotaRound(GotaIcons.queue,
                        outline: false,
                        color: Colors.white,
                        label: l10n.nowPlayingQueueButton,
                        onTap: () => showQueueSheet(context, handler)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.item,
    required this.wet,
    required this.tones,
    required this.size,
    required this.header,
    required this.bottom,
    required this.rise,
    required this.openingArtist,
    required this.onArtist,
  });

  final MediaItem item;
  final bool wet;
  final GotaTones tones;
  final Size size;
  final double header;
  final double bottom;
  final double rise;
  final bool openingArtist;
  final VoidCallback? onArtist;

  @override
  Widget build(BuildContext context) {
    final color = wet ? Colors.white : tones.text;
    final muted = wet ? Colors.white.withValues(alpha: .88) : tones.muted;
    final scaler = MediaQuery.textScalerOf(context);
    final titleSize = item.title.length <= 18 ? 36.0 : (item.title.length <= 36 ? 30.0 : 25.0);
    final width = size.width * .64;
    // Lo que queda tras tres líneas de título y dos de artista.
    final art = math.min(width, bottom - header - 44 - scaler.scale(titleSize) * 3.3 - scaler.scale(18) * 2.7);
    final handler = context.read<AudioPlayerHandler>();
    final minutes = item.duration?.inSeconds ?? 0;
    final stride = minutes > 60 * 60 ? 600 : (minutes > 60 * 12 ? 300 : 60);
    return ColoredBox(
      color: wet ? tones.ink : tones.paper,
      child: Stack(
        children: [
          Positioned(
            left: 24,
            top: header + 6,
            width: width,
            bottom: size.height - bottom,
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (art >= 56)
                    OverlapCoverStack(
                      item: item,
                      overlap: handler.overlapView,
                      size: art,
                      coverBuilder: (context, it) => GotaCover(
                        seed: it.id,
                        artPath: it.gotaArt,
                        artUrl: remoteArtUrlFor(it.gotaArt, it.artUri),
                        size: art,
                        wet: wet,
                      ),
                    ),
                  const SizedBox(height: 22),
                  Semantics(
                    header: true,
                    child: Text(item.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: GotaType.title(titleSize, color)),
                  ),
                  if ((item.artist ?? '').isNotEmpty)
                    GotaTap(
                      onTap: openingArtist ? null : onArtist,
                      radius: 12,
                      sink: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(item.artist!,
                            maxLines: 2, overflow: TextOverflow.ellipsis, style: GotaType.text(18, muted)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          for (var s = stride; s < minutes; s += stride)
            Positioned(
              right: 0,
              top: bottom - rise * s / minutes - 10,
              height: 20,
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    Text('${s ~/ 60}',
                        textScaler: TextScaler.noScaling, style: GotaType.figures(GotaType.strong(13, muted))),
                    const SizedBox(width: 5),
                    Container(width: 10, height: 2, color: muted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Opciones del reproductor con el aspecto de Gota: las mismas de siempre.
Future<void> showGotaPlayerOptions(BuildContext context, AudioPlayerHandler handler) {
  final l10n = AppLocalizations.of(context)!;
  return showGotaSheet<void>(
    context,
    title: GotaStrings.options.of(context),
    builder: (sheet) {
      final tones = GotaTones.of(sheet);
      Widget value(String text, {bool on = false}) => Text(text,
          style: on ? GotaType.strong(15, tones.markText) : GotaType.text(15, tones.muted));
      void leave(VoidCallback then) {
        Navigator.of(sheet).pop();
        then();
      }

      return Column(
        children: [
          StreamBuilder<PlaybackState>(
            stream: handler.playbackState,
            initialData: handler.playbackState.value,
            builder: (_, snapshot) {
              final shuffle = snapshot.data?.shuffleMode == AudioServiceShuffleMode.all;
              final repeat = snapshot.data?.repeatMode ?? AudioServiceRepeatMode.none;
              return Column(children: [
                GotaAction(GotaIcons.shuffle, l10n.nowPlayingShuffleTitle,
                    trailing: value(shuffle ? l10n.nowPlayingOnLabel : l10n.nowPlayingOffLabel, on: shuffle),
                    onTap: () => handler
                        .setShuffleMode(shuffle ? AudioServiceShuffleMode.none : AudioServiceShuffleMode.all)),
                GotaAction(GotaIcons.refresh, l10n.nowPlayingRepeatTitle,
                    trailing: value(
                        switch (repeat) {
                          AudioServiceRepeatMode.one => l10n.nowPlayingRepeatOneLabel,
                          AudioServiceRepeatMode.all => l10n.nowPlayingRepeatAllLabel,
                          _ => l10n.nowPlayingOffLabel,
                        },
                        on: repeat != AudioServiceRepeatMode.none),
                    onTap: () => handler.setRepeatMode(switch (repeat) {
                          AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
                          AudioServiceRepeatMode.all => AudioServiceRepeatMode.one,
                          _ => AudioServiceRepeatMode.none,
                        })),
              ]);
            },
          ),
          ValueListenableBuilder<int>(
            valueListenable: handler.repeatRemaining,
            builder: (_, remaining, __) => GotaAction(GotaIcons.history, l10n.repeatCountTitle,
                detail: remaining > 0 ? l10n.repeatCountRemaining(remaining) : l10n.repeatCountBody,
                onTap: () => leave(() => showRepeatCountSheet(context, handler))),
          ),
          GotaAction(GotaIcons.forward, l10n.playbackSpeedTitle,
              trailing: value(playbackRateLabel(handler.player.speed), on: handler.player.speed != 1),
              onTap: () => leave(() => showPlaybackSpeedSheet(context, handler))),
          Consumer<AudioEffectsService>(
            builder: (_, fx, __) => GotaAction(GotaIcons.bars, l10n.equalizerTitle,
                key: const Key('now_playing_equalizer'),
                trailing: value(fx.equalizerEnabled ? l10n.nowPlayingOnLabel : l10n.nowPlayingOffLabel,
                    on: fx.equalizerEnabled),
                onTap: () => leave(() => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => const EqualizerScreen())))),
          ),
          _SleepAction(handler: handler, onPick: () => leave(() => showSleepTimerPicker(context, handler))),
        ],
      );
    },
  );
}

class _SleepAction extends StatelessWidget {
  const _SleepAction({required this.handler, required this.onPick});
  final AudioPlayerHandler handler;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ValueListenableBuilder<int?>(
      valueListenable: handler.sleepTracksRemaining,
      builder: (context, tracks, _) => StreamBuilder<Duration?>(
        stream: handler.sleepTimerStream,
        initialData: handler.sleepTimerRemainingNow,
        builder: (context, snapshot) {
          final left = snapshot.data;
          final active = tracks != null || left != null;
          return GotaAction(
            GotaIcons.bell,
            l10n.nowPlayingSleepTimerTitle,
            detail: tracks != null
                ? l10n.sleepTracksRemaining(tracks)
                : left != null
                    ? l10n.nowPlayingSleepTimerRemaining(gotaClock(left))
                    : l10n.nowPlayingSleepTimerBody,
            onTap: active ? null : onPick,
            trailing: active ? GotaPill(l10n.commonCancel, onTap: handler.cancelSleepTimer) : null,
          );
        },
      ),
    );
  }
}

/// El mini reproductor de las rutas empujadas.
class GotaMiniPlayer extends StatefulWidget {
  const GotaMiniPlayer({super.key});

  @override
  State<GotaMiniPlayer> createState() => _GotaMiniPlayerState();
}

class _GotaMiniPlayerState extends State<GotaMiniPlayer> with SingleTickerProviderStateMixin, GotaTideState {
  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    return GotaNowPlaying(builder: (context, item) {
      if (item == null) return const SizedBox.shrink();
      final handler = context.read<AudioPlayerHandler>();
      return Material(
        color: tones.paper,
        child: Container(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: tones.line, width: 1.8))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 5, 8, 5),
              child: Row(
                children: [
                  Expanded(
                    child: GotaTap(
                      radius: 30,
                      sink: false,
                      onTap: () => openGotaPlayer(context),
                      child: Row(
                        children: [
                          GotaProgressCover(tide: tide, item: item, size: 56),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GotaType.strong(15, tones.text)),
                                Text(item.artist ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GotaType.text(13, tones.muted)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const GotaPlayButton(size: 48),
                  GotaRound(GotaIcons.next,
                      outline: false, label: GotaStrings.next.of(context), onTap: handler.skipToNext),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// La canción actual en un círculo, con su avance alrededor.
class GotaProgressCover extends StatelessWidget {
  final GotaTide tide;
  final MediaItem item;
  final double size;
  const GotaProgressCover({super.key, required this.tide, required this.item, required this.size});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: ValueListenableBuilder<int>(
          valueListenable: tide.second,
          builder: (_, __, child) => GotaRing(value: tide.fraction, size: size, child: child!),
          child: GotaCover(
            seed: item.id,
            artPath: item.gotaArt,
            artUrl: remoteArtUrlFor(item.gotaArt, item.artUri),
            size: size - 12,
            ring: BorderSide.none,
          ),
        ),
      );
}
