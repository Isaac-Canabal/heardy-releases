import 'dart:async';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/settings_provider.dart';
import '../../screens/equalizer_screen.dart';
import '../../screens/heardy_mixer_screen.dart';
import '../../screens/logic/now_playing_mixin.dart';
import '../../screens/now_playing_route.dart';
import '../../screens/now_playing_screen.dart';
import '../../services/audio_player_handler.dart';
import '../../services/database_helper.dart';
import '../../services/explore_logic.dart';
import '../../services/open_artist_profile.dart';
import '../../services/overlap_view.dart';
import '../../services/playback_speed_logic.dart';
import '../../services/stream_queue_logic.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/desktop_playback_bar.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/marquee_title.dart';
import '../../widgets/waveform_seek_bar.dart';
import '../skin_page.dart';
import 'noir_art.dart';
import 'noir_icons.dart';
import 'noir_strings.dart';
import 'noir_style.dart';
import 'noir_vinyl.dart';
import 'noir_widgets.dart';

/// Lleva la posición a un notificador, para que sólo se repinte quien la usa.
class _ProgressScope extends StatefulWidget {
  final AudioPlayerHandler handler;
  final Duration total;
  final Widget Function(BuildContext context, ValueNotifier<double> progress) builder;
  const _ProgressScope({super.key, required this.handler, required this.total, required this.builder});

  @override
  State<_ProgressScope> createState() => _ProgressScopeState();
}

class _ProgressScopeState extends State<_ProgressScope> {
  final ValueNotifier<double> _progress = ValueNotifier(0);
  StreamSubscription<Duration>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.handler.player.positionStream.listen(_onPosition);
    _onPosition(widget.handler.player.position);
  }

  void _onPosition(Duration position) {
    final total = widget.total.inMilliseconds;
    _progress.value = total <= 0 ? 0 : (position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _progress);
}

/// Onda (o una línea, si no la hay) con los tiempos debajo.
class _Seek extends StatefulWidget {
  final AudioPlayerHandler handler;
  final MediaItem item;
  final double height;
  const _Seek({required this.handler, required this.item, this.height = 52});

  @override
  State<_Seek> createState() => _SeekState();
}

class _SeekState extends State<_Seek> {
  Duration? _scrub;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final total = widget.item.duration ?? Duration.zero;
    return WaveformPeaks(
      mediaItem: widget.item,
      builder: (context, peaks) => StreamBuilder<Duration>(
        stream: widget.handler.player.positionStream,
        initialData: widget.handler.player.position,
        builder: (context, snapshot) {
          final position = snapshot.data ?? Duration.zero;
          final shown = _scrub ?? position;
          final value = '${noirClock(shown)} / ${noirClock(total)}';
          return Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: widget.height,
              child: peaks != null
                  ? WaveformSeekBar(
                      peaks: peaks,
                      position: position,
                      duration: total,
                      height: widget.height,
                      minBarSlot: 4.46,
                      activeColor: AppTheme.primaryLight,
                      inactiveColor: const Color(0xFF8E8283),
                      onSeek: widget.handler.seek,
                      onScrub: (d) => setState(() => _scrub = d),
                      semanticsLabel: l10n.nowPlayingSeekLabel,
                      semanticsValue: value,
                    )
                  : _line(context, l10n, shown, total, value),
            ),
            const SizedBox(height: 4),
            ExcludeSemantics(
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                for (final t in [shown, total])
                  Text(noirClock(t), style: noirSans(13, color: NoirColors.soft).copyWith(fontFeatures: kNoirFigures)),
              ]),
            ),
          ]);
        },
      ),
    );
  }

  Widget _line(BuildContext context, AppLocalizations l10n, Duration shown, Duration total, String value) {
    final max = math.max(1.0, total.inMilliseconds.toDouble());
    return Semantics(
      label: l10n.nowPlayingSeekLabel,
      child: SliderTheme(
        data: SliderThemeData(
          trackHeight: 3,
          activeTrackColor: AppTheme.primaryLight,
          inactiveTrackColor: const Color(0x38FFFFFF),
          disabledInactiveTrackColor: const Color(0x38FFFFFF),
          thumbColor: AppColors.onSurface,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 0),
          trackShape: const _FullTrack(),
        ),
        child: Slider(
          max: max,
          value: shown.inMilliseconds.toDouble().clamp(0.0, max),
          semanticFormatterCallback: (_) => value,
          onChanged: total <= Duration.zero ? null : (v) => setState(() => _scrub = Duration(milliseconds: v.round())),
          onChangeEnd: (v) {
            widget.handler.seek(Duration(milliseconds: v.round()));
            setState(() => _scrub = null);
          },
        ),
      ),
    );
  }
}

class _FullTrack extends RoundedRectSliderTrackShape {
  const _FullTrack();
  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final h = sliderTheme.trackHeight ?? 3;
    return Rect.fromLTWH(offset.dx, offset.dy + (parentBox.size.height - h) / 2, parentBox.size.width, h);
  }
}

/// Aleatorio, anterior, reproducir, siguiente y repetir.
class NoirControls extends StatelessWidget {
  final AudioPlayerHandler handler;
  final double play;
  final bool modes;
  final bool seekButtons;
  const NoirControls(
      {super.key, required this.handler, this.play = 77, this.modes = true, this.seekButtons = false});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return StreamBuilder<PlaybackState>(
      stream: handler.playbackState,
      initialData: handler.playbackState.value,
      builder: (context, snapshot) {
        final state = snapshot.data!;
        final shuffled = state.shuffleMode == AudioServiceShuffleMode.all;
        final repeat = state.repeatMode;
        return LayoutBuilder(builder: (context, box) {
          // Con los siete botones, el de reproducir cede el sitio que falte.
          final size = modes && seekButtons ? math.min(play, math.max(44.0, box.maxWidth - 6 * 44)) : play;
          return Row(
          mainAxisAlignment: modes ? MainAxisAlignment.spaceBetween : MainAxisAlignment.center,
          children: [
            if (modes)
              NoirIconButton(NoirGlyph.shuffle,
                  label: l10n.nowPlayingShuffleTitle,
                  active: shuffled,
                  onTap: () => handler
                      .setShuffleMode(shuffled ? AudioServiceShuffleMode.none : AudioServiceShuffleMode.all)),
            if (seekButtons)
              _SeekStep(handler),
            NoirIconButton(NoirGlyph.skipPrevious,
                size: 27, label: NoirStrings.previous.of(context), onTap: handler.skipToPrevious),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: modes ? 0 : 6),
              child: NoirRingPlay(
                size: size,
                stroke: size > 60 ? 2 : 1.6,
                playing: state.playing,
                label: (state.playing ? NoirStrings.pause : NoirStrings.playShort).of(context),
                onTap: state.playing ? handler.pause : handler.play,
              ),
            ),
            NoirIconButton(NoirGlyph.skipNext,
                size: 27, label: NoirStrings.next.of(context), onTap: handler.skipToNext),
            if (seekButtons)
              _SeekStep(handler, forward: true),
            if (modes)
              NoirIconButton(
                repeat == AudioServiceRepeatMode.one ? NoirGlyph.repeatOne : NoirGlyph.repeat,
                label: l10n.nowPlayingRepeatTitle,
                active: repeat != AudioServiceRepeatMode.none,
                onTap: () => handler.setRepeatMode(switch (repeat) {
                  AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
                  AudioServiceRepeatMode.one => AudioServiceRepeatMode.none,
                  _ => AudioServiceRepeatMode.one,
                }),
              ),
          ],
        );
        });
      },
    );
  }
}

/// Atrás o adelante unos segundos.
class _SeekStep extends StatelessWidget {
  final AudioPlayerHandler handler;
  final bool forward;
  const _SeekStep(this.handler, {this.forward = false});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return IconButton(
      tooltip: forward ? l10n.nowPlayingForward5 : l10n.nowPlayingRewind5,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      icon: Icon(forward ? Icons.forward_5_rounded : Icons.replay_5_rounded, size: 25, color: AppColors.onSurface),
      onPressed: () => handler.seekRelative(Duration(seconds: forward ? 5 : -5)),
    );
  }
}

/// Botón con el nombre debajo: Letra, Cola, Mezclar, Ecualizador.
class _Action extends StatelessWidget {
  final NoirGlyph glyph;
  final String label;
  final VoidCallback onTap;
  final bool active;
  const _Action(this.glyph, this.label, this.onTap, {this.active = false});

  @override
  Widget build(BuildContext context) => NoirPress(
        onTap: onTap,
        label: label,
        selected: active,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52, minWidth: 44),
          child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            NoirIcon(glyph, size: 22, color: active ? AppTheme.primaryLight : AppColors.onSurface),
            const SizedBox(height: 6),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                style: noirSans(12, color: active ? AppTheme.primaryLight : NoirColors.soft)),
          ]),
        ),
      );
}

/// Abre el mezclador con lo que suena, si está en la biblioteca.
Future<void> openNoirMixer(BuildContext context, MediaItem? item, void Function(Route<void>) push) async {
  final song = item == null || item.extras?['isStream'] == true
      ? null
      : await DatabaseHelper.instance.getSongById(item.id);
  push(HeardyMixerScreen.route(preselectA: song));
}

/// El reproductor a pantalla completa (móvil).
class NoirNowPlaying extends StatefulWidget {
  const NoirNowPlaying({super.key});

  @override
  State<NoirNowPlaying> createState() => _NoirNowPlayingState();
}

class _NoirNowPlayingState extends State<NoirNowPlaying> with NowPlayingMixin {
  @override
  Widget build(BuildContext context) {
    final handler = context.watch<AudioPlayerHandler>();
    final settings = context.watch<SettingsProvider>();
    final look = NoirLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: NoirColors.ground,
      body: StreamBuilder<MediaItem?>(
        stream: handler.mediaItem,
        initialData: handler.mediaItem.value,
        builder: (context, snapshot) {
          final real = snapshot.data;
          if (real == null) {
            return SafeArea(
              child: Column(children: [
                Align(alignment: Alignment.centerLeft, child: _close(context)),
                Expanded(
                    child: NoirEmpty(
                        title: NoirStrings.nothing.of(context), body: NoirStrings.nothingBody.of(context))),
              ]),
            );
          }
          trackCover(real);
          return Stack(children: [
            if (look.glow)
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 120,
                child: IgnorePointer(child: ExcludeSemantics(child: NoirArt('montes', opacity: .42))),
              ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: LayoutBuilder(builder: (context, box) {
                    final size = math.min(341.0, math.min(box.maxWidth * .87, box.maxHeight * .41));
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight),
                        child: ValueListenableBuilder<OverlapView?>(
                          valueListenable: handler.overlapView,
                          builder: (context, view, _) {
                            final item = displayedMediaItem(real, view);
                            return Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _header(context, handler, real),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  child: _Record(handler: handler, item: item, size: size),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 24),
                                  child: _titles(context, item, real, l10n),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 4),
                                  child: _Seek(handler: handler, item: real),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: settings.showSeekButtons ? 0 : 18),
                                  child: NoirControls(
                                    handler: handler,
                                    play: box.maxHeight < 680 ? 66 : 77,
                                    seekButtons: settings.showSeekButtons,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                                  child: Row(children: [
                                    Expanded(
                                      child: GuideTarget(
                                        GuideTargetId.lyrics,
                                        child: _Action(NoirGlyph.lyrics, l10n.nowPlayingLyricsButton,
                                            () => showLyricsSheet(context, handler, real, dominantColor)),
                                      ),
                                    ),
                                    Expanded(
                                      child: _Action(NoirGlyph.queue, l10n.nowPlayingQueueButton,
                                          () => showQueueSheet(context, handler)),
                                    ),
                                    Expanded(
                                      child: _Action(
                                          NoirGlyph.mix,
                                          NoirStrings.mix.of(context),
                                          () => openNoirMixer(context, real, (r) {
                                                if (mounted) Navigator.of(this.context).push(r);
                                              })),
                                    ),
                                    Expanded(
                                      child: _Action(
                                          NoirGlyph.tune,
                                          NoirStrings.equalizer.of(context),
                                          () => Navigator.of(context)
                                              .push(MaterialPageRoute(builder: (_) => const EqualizerScreen()))),
                                    ),
                                  ]),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _close(BuildContext context) => NoirIconButton(NoirGlyph.down,
      box: 52, label: NoirStrings.closePlayer.of(context), onTap: () => Navigator.of(context).maybePop());

  Widget _header(BuildContext context, AudioPlayerHandler handler, MediaItem item) {
    final id = item.extras?['playlist_id'] as String? ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(children: [
        _close(context),
        Expanded(
          child: NoirFromLink(
            item: item,
            onTap: id.isEmpty ? null : () => Navigator.of(context).pushNamed('/playlist', arguments: id),
          ),
        ),
        NoirPlayerOptions(handler: handler, onTap: () => showPlayerOptions(context, handler)),
      ]),
    );
  }

  Widget _titles(BuildContext context, MediaItem item, MediaItem real, AppLocalizations l10n) => Row(children: [
        Expanded(child: NoirTitles(item: item, busy: openingArtist, onArtist: openArtist)),
        if (showsPhoneAddButton(real))
          NoirIconButton(NoirGlyph.addToList,
              key: const Key('now_playing_add_button'),
              label: l10n.nowPlayingAddButton,
              onTap: () => addCurrentToPlaylist(real)),
      ]);
}

class NoirTitles extends StatelessWidget {
  final MediaItem item;
  final bool busy;
  final void Function(String) onArtist;
  final double size;
  const NoirTitles({super.key, required this.item, required this.busy, required this.onArtist, this.size = 30});

  @override
  Widget build(BuildContext context) {
    final artist = (item.artist ?? '').trim();
    return AnimatedSwitcher(
      duration: Duration(milliseconds: noirReducedMotion(context) ? 0 : 260),
      layoutBuilder: (current, previous) =>
          Stack(alignment: Alignment.centerLeft, children: [...previous, if (current != null) current]),
      child: Column(
        key: ValueKey(item.id),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MarqueeTitle(item.title, style: noirSerif(size, height: 1.15)),
          NoirPress(
            onTap: artist.isEmpty || busy ? null : () => onArtist(artist),
            label: artist.isEmpty ? AppLocalizations.of(context)!.commonUnknownArtist : artist,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: Text(artist.isEmpty ? AppLocalizations.of(context)!.commonUnknownArtist : artist,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(16, color: NoirColors.soft)),
                ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.only(left: 10),
                    child: SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 1.6)),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

/// «Suena desde» y el nombre de la playlist.
class NoirFromLink extends StatelessWidget {
  final MediaItem item;
  final VoidCallback? onTap;
  const NoirFromLink({super.key, required this.item, this.onTap});

  @override
  Widget build(BuildContext context) {
    final from = item.album ?? '';
    if (from.isEmpty) return const SizedBox.shrink();
    return NoirPress(
      onTap: onTap,
      label: '${NoirStrings.playingFrom.of(context)} $from',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
          Text(NoirStrings.playingFrom.of(context),
              style: noirSans(10, color: NoirColors.soft).copyWith(letterSpacing: 1.8)),
          const SizedBox(height: 4),
          Text(from,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(14, weight: FontWeight.w500)),
        ]),
      ),
    );
  }
}

/// Opciones del reproductor, con un punto si algo no está en su valor normal.
class NoirPlayerOptions extends StatelessWidget {
  final AudioPlayerHandler handler;
  final VoidCallback onTap;
  const NoirPlayerOptions({super.key, required this.handler, required this.onTap});

  @override
  Widget build(BuildContext context) => StreamBuilder<Duration?>(
        stream: handler.sleepTimerStream,
        initialData: handler.sleepTimerRemainingNow,
        builder: (context, sleep) {
          final on = sleep.data != null ||
              handler.sleepTracksRemaining.value != null ||
              !isDefaultPlayback(handler.player.speed, handler.player.pitch);
          return Stack(alignment: Alignment.center, children: [
            NoirIconButton(NoirGlyph.dots, box: 52, label: NoirStrings.more.of(context), onTap: onTap),
            if (on)
              Positioned(
                top: 12,
                right: 11,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: AppTheme.primaryLight),
                ),
              ),
          ]);
        },
      );
}

class _Record extends StatelessWidget {
  final AudioPlayerHandler handler;
  final MediaItem item;
  final double size;
  const _Record({required this.handler, required this.item, required this.size});

  @override
  Widget build(BuildContext context) => _ProgressScope(
        key: ValueKey(item.id),
        handler: handler,
        total: item.duration ?? Duration.zero,
        builder: (context, progress) => NoirPlayingBuilder(
          builder: (context, _, playing) =>
              GuideTarget(GuideTargetId.skin6, child: NoirTurntable(item: item, playing: playing, progress: progress, size: size)),
        ),
      );
}

/// Tarjeta de lo que suena sobre la barra de navegación.
class NoirMiniPlayer extends StatelessWidget {
  const NoirMiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final handler = context.watch<AudioPlayerHandler>();
    return StreamBuilder<MediaItem?>(
      stream: handler.mediaItem,
      initialData: handler.mediaItem.value,
      builder: (context, snapshot) {
        final item = snapshot.data;
        if (item == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
          child: Container(
            clipBehavior: Clip.antiAlias,
            constraints: const BoxConstraints(minHeight: 58),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: const Color(0x2EFFFFFF)),
              gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF1D1617), Color(0xFF0E090A)]),
              boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 18, offset: Offset(0, 6))],
            ),
            child: Row(children: [
              Expanded(
                child: NoirPress(
                  scale: false,
                  onTap: () {
                    final shell = SkinShellScope.maybeOf(context);
                    shell == null ? Navigator.of(context).push(nowPlayingRoute()) : shell.openNowPlaying();
                  },
                  label: '${item.title}, ${item.artist ?? ''}',
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(5, 5, 4, 5),
                    child: Row(children: [
                      NoirCover(
                        path: item.extras?['artPath'] as String?,
                        url: remoteArtUrlFor(item.extras?['artPath'] as String? ?? '', item.artUri),
                        seed: item.id,
                        size: 46,
                        radius: 11,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(15)),
                          const SizedBox(height: 2),
                          Text(item.artist ?? '',
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(12.5, color: NoirColors.soft)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
              NoirPlayingBuilder(
                builder: (context, _, playing) => NoirRingPlay(
                  playing: playing,
                  label: (playing ? NoirStrings.pause : NoirStrings.playShort).of(context),
                  onTap: playing ? handler.pause : handler.play,
                ),
              ),
              NoirIconButton(NoirGlyph.skipNext,
                  size: 20, label: NoirStrings.next.of(context), onTap: handler.skipToNext),
              const SizedBox(width: 4),
            ]),
          ),
        );
      },
    );
  }
}

enum _Side { record, lyrics, queue }

/// Columna derecha de escritorio: el tocadiscos y todo lo de lo que suena. La
/// letra y la cola ocupan el sitio del disco.
class NoirDesktopNowPlaying extends StatefulWidget {
  final SkinShell shell;
  const NoirDesktopNowPlaying({super.key, required this.shell});

  @override
  State<NoirDesktopNowPlaying> createState() => _NoirDesktopNowPlayingState();
}

class _NoirDesktopNowPlayingState extends State<NoirDesktopNowPlaying> with NowPlayingMixin {
  _Side _side = _Side.record;

  void _toggle(_Side side) => setState(() => _side = _side == side ? _Side.record : side);

  @override
  Widget build(BuildContext context) {
    final handler = context.watch<AudioPlayerHandler>();
    final seekButtons = context.select<SettingsProvider, bool>((s) => s.showSeekButtons);
    final l10n = AppLocalizations.of(context)!;
    return StreamBuilder<MediaItem?>(
      stream: handler.mediaItem,
      initialData: handler.mediaItem.value,
      builder: (context, snapshot) {
        final real = snapshot.data;
        if (real == null) {
          return NoirEmpty(title: NoirStrings.nothing.of(context), body: NoirStrings.nothingBody.of(context));
        }
        trackCover(real);
        final id = real.extras?['playlist_id'] as String? ?? '';
        return ValueListenableBuilder<OverlapView?>(
          valueListenable: handler.overlapView,
          builder: (context, view, _) {
            final item = displayedMediaItem(real, view);
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
              child: Column(children: [
                Row(children: [
                  NoirIconButton(NoirGlyph.next,
                      size: 20,
                      label: NoirStrings.hidePanel.of(context),
                      onTap: () => widget.shell.setPanelOpen(false)),
                  Expanded(
                      child: NoirFromLink(
                          item: real, onTap: id.isEmpty ? null : () => widget.shell.openPlaylist(id))),
                  NoirPlayerOptions(handler: handler, onTap: () => showPlayerOptions(context, handler)),
                ]),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: switch (_side) {
                      _Side.record => LayoutBuilder(
                          builder: (context, box) => Center(
                                child: _Record(
                                    handler: handler,
                                    item: item,
                                    size: math.min(box.maxWidth, box.maxHeight).clamp(60.0, 360.0) * .96),
                              )),
                      _Side.lyrics => LyricsBottomSheet(
                          mediaItem: real, audioHandler: handler, dominantColor: dominantColor, embedded: true),
                      _Side.queue => QueueBottomSheet(audioHandler: handler, embedded: true),
                    },
                  ),
                ),
                Row(children: [
                  Expanded(child: NoirTitles(item: item, busy: openingArtist, onArtist: _artist, size: 25)),
                  if (showsPhoneAddButton(real))
                    NoirIconButton(NoirGlyph.addToList,
                        label: l10n.nowPlayingAddButton, onTap: () => addCurrentToPlaylist(real)),
                ]),
                const SizedBox(height: 4),
                _Seek(handler: handler, item: real, height: 44),
                NoirControls(handler: handler, play: 60),
                Row(children: [
                  Expanded(
                    child: GuideTarget(GuideTargetId.lyrics,
                        child: _Action(NoirGlyph.lyrics, l10n.nowPlayingLyricsButton, () => _toggle(_Side.lyrics),
                            active: _side == _Side.lyrics)),
                  ),
                  Expanded(
                    child: _Action(NoirGlyph.queue, l10n.nowPlayingQueueButton, () => _toggle(_Side.queue),
                        active: _side == _Side.queue),
                  ),
                  Expanded(
                    child: _Action(NoirGlyph.mix, NoirStrings.mix.of(context),
                        () => openNoirMixer(context, real, widget.shell.push)),
                  ),
                  Expanded(
                    child: _Action(NoirGlyph.tune, NoirStrings.equalizer.of(context),
                        () => widget.shell.push(MaterialPageRoute(builder: (_) => const EqualizerScreen()))),
                  ),
                ]),
                // En la fila de arriba no caben siete botones con la columna estrecha.
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (seekButtons) _SeekStep(handler),
                  const DesktopVolumeControl(),
                  if (seekButtons) _SeekStep(handler, forward: true),
                ]),
              ]),
            );
          },
        );
      },
    );
  }

  /// El perfil se abre en el contenido: la columna no tiene su `Navigator`.
  Future<void> _artist(String credits) async {
    if (openingArtist) return;
    await openArtistProfile(
      context,
      credits,
      isMounted: () => mounted,
      setBusy: (busy) => setState(() => openingArtist = busy),
      pushRoute: widget.shell.push,
    );
  }
}

/// Barra inferior de escritorio cuando la columna del vinilo está cerrada.
class NoirDesktopBar extends StatelessWidget {
  final SkinShell shell;
  const NoirDesktopBar({super.key, required this.shell});

  @override
  Widget build(BuildContext context) {
    final handler = context.watch<AudioPlayerHandler>();
    return StreamBuilder<MediaItem?>(
      stream: handler.mediaItem,
      initialData: handler.mediaItem.value,
      builder: (context, snapshot) {
        final item = snapshot.data;
        if (item == null) return const SizedBox.shrink();
        return DecoratedBox(
          decoration: const BoxDecoration(
              color: Color(0xFF0B0708), border: Border(top: BorderSide(color: NoirColors.line))),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Row(children: [
              Expanded(
                flex: 3,
                child: NoirRow(
                  leading: NoirCover(
                      path: item.extras?['artPath'] as String?,
                      url: remoteArtUrlFor(item.extras?['artPath'] as String? ?? '', item.artUri),
                      seed: item.id,
                      size: 46,
                      radius: 9),
                  title: item.title,
                  subtitle: item.artist ?? '',
                  onTap: () => shell.setPanelOpen(true),
                ),
              ),
              const SizedBox(width: 12),
              NoirControls(handler: handler, play: 44, modes: false),
              const SizedBox(width: 16),
              Expanded(flex: 4, child: _Seek(handler: handler, item: item, height: 26)),
              const SizedBox(width: 12),
              NoirIconButton(NoirGlyph.previous,
                  label: NoirStrings.showPanel.of(context), onTap: () => shell.setPanelOpen(true)),
            ]),
          ),
        );
      },
    );
  }
}
