import 'dart:async';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/music_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/audio_player_handler.dart';
import 'sumi_look.dart';
import 'sumi_parts.dart';
import 'sumi_print.dart';
import 'sumi_strings.dart';

String? sumiPlaylistOf(MediaItem? item) {
  final id = item?.extras?['playlist_id'];
  return id is String && id.isNotEmpty ? id : null;
}

/// La lámina de lo que suena es la de su lista; una canción suelta tiene la suya.
SumiArtwork sumiArtworkOf(SumiLook look, MediaItem item) => look.artworkOf(sumiPlaylistOf(item) ?? item.id);

/// Nombre de la lista de la que viene [item], o vacío.
String sumiSourceName(BuildContext context, MediaItem item) {
  final id = sumiPlaylistOf(item);
  if (id == null) return '';
  for (final p in context.read<MusicProvider>().playlists) {
    if (p.id == id) return p.name;
  }
  return item.album ?? '';
}

/// Reconstruye con lo que hay cargado, `null` si no hay nada.
class SumiNowItem extends StatelessWidget {
  final Widget Function(BuildContext context, AudioPlayerHandler handler, MediaItem? item) builder;
  const SumiNowItem({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    return StreamBuilder<MediaItem?>(
      stream: handler.mediaItem,
      initialData: handler.mediaItem.value,
      builder: (context, snapshot) => builder(context, handler, snapshot.data),
    );
  }
}

/// Play o pausa, con espera mientras carga.
class SumiPlayButton extends StatelessWidget {
  final double size;
  final Color color, onColor;
  const SumiPlayButton({super.key, this.size = 60, required this.color, required this.onColor});

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    return StreamBuilder<PlaybackState>(
      stream: handler.playbackState,
      initialData: handler.playbackState.value,
      builder: (context, snapshot) {
        final state = snapshot.data!;
        final waiting = state.processingState == AudioProcessingState.loading ||
            state.processingState == AudioProcessingState.buffering;
        return SumiRound(
          state.playing ? SumiGlyph.pausa : SumiGlyph.play,
          label: (state.playing ? SumiStrings.pause : SumiStrings.play).of(context),
          color: color,
          onColor: onColor,
          size: size,
          busy: waiting && state.playing,
          onTap: state.playing ? handler.pause : handler.play,
        );
      },
    );
  }
}

class SumiTransport extends StatelessWidget {
  final Color ink, paper;
  final double play;
  final double gap;
  const SumiTransport({super.key, this.ink = sumiInk, this.paper = sumiCut, this.play = 72, this.gap = 30});

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    final seek = context.select<SettingsProvider, bool>((s) => s.showSeekButtons);
    Widget jump(int seconds) => Tooltip(
          message: (seconds < 0 ? SumiStrings.back10 : SumiStrings.forward10).of(context),
          child: SumiTap(
            radius: BorderRadius.circular(24),
            onTap: () => handler.seekRelative(Duration(seconds: seconds)),
            child: SizedBox.square(
              dimension: 48,
              child: Icon(seconds < 0 ? Icons.replay_10 : Icons.forward_10, color: ink, size: 26),
            ),
          ),
        );
    final space = seek ? gap / 3 : gap;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (seek) ...[jump(-10), SizedBox(width: space)],
        SumiTool(SumiGlyph.ant, label: SumiStrings.previous.of(context), color: ink, onTap: handler.skipToPrevious),
        SizedBox(width: space),
        SumiPlayButton(size: play, color: ink, onColor: paper),
        SizedBox(width: space),
        SumiTool(SumiGlyph.sig, label: SumiStrings.next.of(context), color: ink, onTap: handler.skipToNext),
        if (seek) ...[SizedBox(width: space), jump(10)],
      ]),
    );
  }
}

/// Avisa en cada posición nueva, y solo mientras [active].
class SumiClock extends ChangeNotifier {
  final AudioPlayerHandler handler;
  StreamSubscription<Duration>? _positions;
  SumiClock(this.handler);

  set active(bool on) {
    if (on == (_positions != null)) return;
    if (on) {
      _positions = handler.player.positionStream.listen((_) => notifyListeners());
    } else {
      _positions?.cancel();
      _positions = null;
    }
  }

  /// Avance mientras se arrastra el sol o la línea; `null` sigue a la canción.
  double? _drag;
  double? get drag => _drag;
  set drag(double? value) {
    _drag = value?.clamp(0.0, 1.0);
    notifyListeners();
  }

  /// Suelta el arrastre donde quedó.
  Future<void> drop(MediaItem item) async {
    final to = _drag;
    if (to != null) await handler.seek(_total(item) * to);
    if (_disposed) return;
    drag = null;
  }

  bool _disposed = false;

  Duration _total(MediaItem item) => item.duration ?? handler.player.duration ?? Duration.zero;

  double progress(MediaItem item) {
    if (_drag != null) return _drag!;
    final total = _total(item).inMilliseconds;
    return total <= 0 ? 0 : math.min(1, handler.player.position.inMilliseconds / total);
  }

  @override
  void dispose() {
    _disposed = true;
    _positions?.cancel();
    super.dispose();
  }
}

/// Línea de tinta con los tiempos debajo.
class SumiSeek extends StatelessWidget {
  final MediaItem item;
  final SumiClock clock;
  final Color ink;
  const SumiSeek({super.key, required this.item, required this.clock, this.ink = sumiInk});

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    final total = (item.duration ?? handler.player.duration ?? Duration.zero).inMilliseconds;
    final style = sumiText(15, ink).copyWith(fontFeatures: sumiFigures);
    return ListenableBuilder(
      listenable: clock,
      builder: (context, _) {
        final now = total <= 0 ? 0.0 : handler.player.position.inMilliseconds.clamp(0, total).toDouble();
        final value = clock.drag == null ? now : clock.drag! * total;
        String at(double ms) => sumiTime(ms ~/ 1000);
        return Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            height: 44,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: ink,
                inactiveTrackColor: ink.withValues(alpha: .45),
                disabledActiveTrackColor: ink.withValues(alpha: .45),
                disabledInactiveTrackColor: ink.withValues(alpha: .45),
                thumbColor: ink,
                overlayColor: ink.withValues(alpha: .1),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
                trackShape: const _EdgeTrack(),
              ),
              child: Slider(
                max: math.max(1, total).toDouble(),
                value: value.clamp(0, math.max(1, total)).toDouble(),
                semanticFormatterCallback: (v) =>
                    SumiStrings.positionOf.of(context, {'a': at(v), 'b': at(total.toDouble())}),
                onChanged: total <= 0 ? null : (v) => clock.drag = v / total,
                onChangeEnd: (_) => clock.drop(item),
              ),
            ),
          ),
          ExcludeSemantics(
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(at(value), style: style),
              Text(total <= 0 ? '' : at(total.toDouble()), style: style),
            ]),
          ),
        ]);
      },
    );
  }
}

/// La línea llega a los bordes, como en una regla impresa.
class _EdgeTrack extends RectangularSliderTrackShape {
  const _EdgeTrack();
  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    const h = 2.0;
    return Rect.fromLTWH(offset.dx + 8, offset.dy + (parentBox.size.height - h) / 2, parentBox.size.width - 16, h);
  }
}
