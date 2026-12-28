import 'dart:async';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../services/audio_player_handler.dart';
import 'gota_character.dart';
import 'gota_palette.dart';
import 'gota_strings.dart';

/// Altura de la superficie para una fracción de la canción, y al revés.
/// [bottom] es el nivel al empezar y [top] al terminar.
double tideLevel(double fraction, {required double bottom, required double top}) =>
    bottom - (bottom - top) * fraction.clamp(0.0, 1.0);

double tideFraction(double y, {required double bottom, required double top}) =>
    bottom <= top ? 0 : ((bottom - y) / (bottom - top)).clamp(0.0, 1.0);

/// La superficie en [x]: dos ondas de distinto paso, como en el boceto.
double tideSurface(double x, {required double level, required double swell, required double phase}) =>
    level + math.sin(x / 62 + phase) * swell + math.sin(x / 31 - phase * 1.4) * swell * .35;

String gotaClock(Duration d) {
  final hours = d.inHours, minutes = d.inMinutes % 60;
  final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
  return hours > 0 ? '$hours:${minutes.toString().padLeft(2, '0')}:$seconds' : '$minutes:$seconds';
}

/// Posición de la canción y oleaje. Avisa como mucho a 30 cuadros por segundo y
/// sólo mientras algo se mueve: quien lo escucha repinta, no reconstruye.
class GotaTide extends ChangeNotifier {
  GotaTide(this.handler, TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
    _subscriptions = [
      handler.mediaItem.listen((_) => _refresh()),
      handler.playbackState.map((s) => s.playing).distinct().listen((_) => _refresh()),
      handler.player.positionStream.listen((_) {
        if (!_ticker.isActive) _refresh();
      }),
    ];
  }

  static const _frame = Duration(milliseconds: 32);

  final AudioPlayerHandler handler;
  late final Ticker _ticker;
  late final List<StreamSubscription<Object?>> _subscriptions;

  /// La posición redondeada al segundo, para los textos.
  final ValueNotifier<int> second = ValueNotifier(0);

  Duration _last = Duration.zero;
  double _fraction = 0;
  double swell = 0;
  double phase = 0;
  double? _held;
  bool _still = false;

  /// Con las animaciones reducidas no hay olas; el nivel sigue a la canción.
  set still(bool value) {
    if (value == _still) return;
    _still = value;
    _refresh();
  }

  bool get playing => handler.playbackState.value.playing;
  Duration get duration => handler.mediaItem.value?.duration ?? Duration.zero;
  double get fraction => _held ?? _fraction;
  bool get dragging => _held != null;
  Duration get position => duration * fraction;

  void _refresh() {
    _read();
    if (!_still && (playing || swell > .05)) {
      if (!_ticker.isActive) {
        _last = Duration.zero;
        _ticker.start();
      }
    } else if (_ticker.isActive) {
      _ticker.stop();
      swell = 0;
    }
    notifyListeners();
  }

  void _read() {
    final total = duration.inMilliseconds;
    _fraction = total <= 0 ? 0 : (handler.player.position.inMilliseconds / total).clamp(0.0, 1.0);
    second.value = position.inSeconds;
  }

  void _tick(Duration elapsed) {
    if (elapsed - _last < _frame) return;
    final seconds = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    phase += seconds / .9;
    swell += ((playing ? 4 : 0) - swell) * math.min(1, seconds * 3.6);
    if (!playing && swell < .05) {
      swell = 0;
      _ticker.stop();
    }
    _read();
    notifyListeners();
  }

  /// Mientras se arrastra, el nivel sigue al dedo y la canción no se mueve.
  void hold(double fraction) {
    _held = fraction.clamp(0.0, 1.0);
    second.value = position.inSeconds;
    notifyListeners();
  }

  Future<void> release() async {
    final target = _held;
    if (target == null) return;
    _held = null;
    _fraction = target;
    // El último segundo saltaría a la canción siguiente al soltar.
    final last = duration - const Duration(milliseconds: 500);
    final to = duration * target;
    if (duration > Duration.zero) await handler.seek(to > last && last > Duration.zero ? last : to);
  }

  void cancel() {
    if (_held == null) return;
    _held = null;
    _refresh();
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _ticker.dispose();
    second.dispose();
    super.dispose();
  }
}

/// Estado con una marea propia, atada a su visibilidad.
mixin GotaTideState<W extends StatefulWidget> on State<W>, SingleTickerProviderStateMixin<W> {
  late final GotaTide tide;

  @override
  void initState() {
    super.initState();
    tide = GotaTide(context.read<AudioPlayerHandler>(), this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    tide.still = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    tide.dispose();
    super.dispose();
  }
}

/// Lo que queda bajo la superficie.
class GotaWetClipper extends CustomClipper<Path> {
  GotaWetClipper(this.tide, {required this.bottom, required this.top}) : super(reclip: tide);
  final GotaTide tide;
  final double bottom;
  final double top;

  @override
  Path getClip(Size size) => tidePath(tide, size, bottom: bottom, top: top);

  @override
  bool shouldReclip(GotaWetClipper old) => old.tide != tide || old.bottom != bottom || old.top != top;
}

Path tidePath(GotaTide tide, Size size, {required double bottom, required double top}) {
  final level = tideLevel(tide.fraction, bottom: bottom, top: top);
  final path = Path()..moveTo(0, size.height);
  for (var x = 0.0; x <= size.width + 13; x += 13) {
    path.lineTo(x, tideSurface(x, level: level, swell: tide.swell, phase: tide.phase));
  }
  return path
    ..lineTo(size.width + 13, size.height)
    ..close();
}

/// Gota (o un tirador, si está oculta) sobre la superficie y la zona donde se
/// arrastra. Ocupa todo el alto de su padre.
class GotaFloatZone extends StatelessWidget {
  final GotaTide tide;
  final double bottom;
  final double top;

  /// Ancho total de la tinta: la ola se calcula sobre él.
  final double inkWidth;

  /// Centro de Gota y franja sensible, en coordenadas de la tinta.
  final double center;
  final double zoneLeft;
  final double characterWidth;

  /// Parte alta que no responde al arrastre (botones).
  final double zoneTop;
  final double zoneBottom;

  const GotaFloatZone({
    super.key,
    required this.tide,
    required this.bottom,
    required this.top,
    required this.inkWidth,
    required this.center,
    required this.zoneLeft,
    this.characterWidth = 124,
    required this.zoneTop,
    required this.zoneBottom,
  });

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final height = GotaCharacter.heightFor(GotaPose.float, characterWidth);
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomMultiChildLayout(
              delegate: _FloatLayout(this, tones.character ? height : 20, tones.character ? 1 : 13),
              children: [
                LayoutId(
                  id: 0,
                  child: AnimatedBuilder(
                    animation: tide,
                    builder: (_, child) => Transform.rotate(
                      angle: math.cos(center / 62 + tide.phase) * tide.swell * .9 * math.pi / 180,
                      alignment: Alignment.bottomCenter,
                      child: child,
                    ),
                    child: tones.character
                        ? StreamBuilder<bool>(
                            stream: tide.handler.playbackState.map((s) => s.playing).distinct(),
                            initialData: tide.playing,
                            builder: (_, playing) => GotaCharacter(GotaPose.float,
                                width: characterWidth, playing: playing.data ?? false),
                          )
                        : Container(
                            width: 56,
                            height: 20,
                            decoration: BoxDecoration(
                              color: tones.accent,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [BoxShadow(color: tones.ink, spreadRadius: 4)],
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: zoneLeft,
          right: 0,
          top: zoneTop,
          bottom: zoneBottom,
          child: GotaTideSlider(tide: tide, bottom: bottom - zoneTop, top: top - zoneTop, grab: height + 24),
        ),
      ],
    );
  }
}

class _FloatLayout extends MultiChildLayoutDelegate {
  _FloatLayout(this.zone, this.height, this.sink) : super(relayout: zone.tide);
  final GotaFloatZone zone;
  final double height;
  final double sink;

  @override
  void performLayout(Size size) {
    final child = layoutChild(0, BoxConstraints.loose(size));
    final level = tideLevel(zone.tide.fraction, bottom: zone.bottom, top: zone.top);
    final y = tideSurface(zone.center, level: level, swell: zone.tide.swell, phase: zone.tide.phase) + 4;
    positionChild(0, Offset(zone.center - child.width / 2, y - child.height + (sink > 1 ? 9 : 0)));
  }

  @override
  bool shouldRelayout(_FloatLayout old) => old.zone != zone || old.height != height;
}

/// Control vertical de la posición: arrastre, toque, flechas del teclado y
/// acciones de accesibilidad (cinco segundos por paso).
class GotaTideSlider extends StatefulWidget {
  final GotaTide tide;
  final double bottom;
  final double top;

  /// Distancia por encima de la superficie en la que se agarra a Gota: el nivel
  /// no salta al tocarla.
  final double grab;
  const GotaTideSlider({super.key, required this.tide, required this.bottom, required this.top, this.grab = 90});

  @override
  State<GotaTideSlider> createState() => _GotaTideSliderState();
}

class _GotaTideSliderState extends State<GotaTideSlider> {
  double _offset = 0;
  bool _focused = false;

  void _step(int seconds) => widget.tide.handler.seekRelative(Duration(seconds: seconds));

  void _to(double y) =>
      widget.tide.hold(tideFraction(y + _offset, bottom: widget.bottom, top: widget.top));

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    return FocusableActionDetector(
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      mouseCursor: SystemMouseCursors.resizeUpDown,
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.arrowUp): _StepIntent(5),
        SingleActivator(LogicalKeyboardKey.arrowRight): _StepIntent(5),
        SingleActivator(LogicalKeyboardKey.arrowDown): _StepIntent(-5),
        SingleActivator(LogicalKeyboardKey.arrowLeft): _StepIntent(-5),
      },
      actions: {
        _StepIntent: CallbackAction<_StepIntent>(onInvoke: (i) {
          _step(i.seconds);
          return null;
        }),
      },
      child: ValueListenableBuilder<int>(
        valueListenable: widget.tide.second,
        builder: (context, second, child) => Semantics(
          key: const Key('gota_tide_slider'),
          container: true,
          slider: true,
          label: l10n.nowPlayingSeekLabel,
          hint: GotaStrings.dragHint.of(context),
          value: l10n.nowPlayingSeekValue(
              gotaClock(Duration(seconds: second)), gotaClock(widget.tide.duration)),
          increasedValue: l10n.nowPlayingForward5,
          decreasedValue: l10n.nowPlayingRewind5,
          onIncrease: () => _step(5),
          onDecrease: () => _step(-5),
          child: child,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (d) {
            _offset = 0;
            _to(d.localPosition.dy);
            widget.tide.release();
          },
          onVerticalDragStart: (d) {
            final level = tideLevel(widget.tide.fraction, bottom: widget.bottom, top: widget.top);
            final above = level - d.localPosition.dy;
            _offset = above > -30 && above < widget.grab ? above : 0;
            _to(d.localPosition.dy);
          },
          onVerticalDragUpdate: (d) => _to(d.localPosition.dy),
          onVerticalDragEnd: (_) => widget.tide.release(),
          onVerticalDragCancel: widget.tide.cancel,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: _focused ? Border.all(color: tones.mark, width: 3) : null,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _StepIntent extends Intent {
  const _StepIntent(this.seconds);
  final int seconds;
}

/// La barra de siempre, para ir a un segundo exacto.
class GotaSeekBar extends StatelessWidget {
  final GotaTide tide;
  final Color color;
  final Color thumb;
  const GotaSeekBar({super.key, required this.tide, required this.color, required this.thumb});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final style = GotaType.figures(GotaType.strong(15, color));
    return ValueListenableBuilder<int>(
      valueListenable: tide.second,
      builder: (context, second, _) {
        final total = tide.duration.inSeconds;
        String describe(double v) =>
            l10n.nowPlayingSeekValue(gotaClock(Duration(seconds: v.round())), gotaClock(tide.duration));
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(gotaClock(Duration(seconds: second)), style: style),
                  Text(gotaClock(tide.duration), style: style),
                ],
              ),
            ),
            SizedBox(
              height: 44,
              child: SliderTheme(
                data: SliderThemeData(
                  trackHeight: 4,
                  activeTrackColor: color,
                  inactiveTrackColor: color.withValues(alpha: .3),
                  thumbColor: thumb,
                  overlayColor: thumb.withValues(alpha: .2),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8, elevation: 0, pressedElevation: 0),
                  trackShape: const _FlatTrack(),
                ),
                child: Semantics(
                  label: l10n.nowPlayingSeekLabel,
                  child: Slider(
                    key: const Key('gota_seek_bar'),
                    max: total <= 0 ? 1 : total.toDouble(),
                    value: total <= 0 ? 0 : second.clamp(0, total).toDouble(),
                    semanticFormatterCallback: describe,
                    onChanged: total <= 0 ? null : (v) => tide.hold(v / total),
                    onChangeEnd: (_) => tide.release(),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Pista a todo el ancho y sin el realce de la parte activa.
class _FlatTrack extends RoundedRectSliderTrackShape {
  const _FlatTrack();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final height = sliderTheme.trackHeight ?? 4;
    return Rect.fromLTWH(
        offset.dx + 8, offset.dy + (parentBox.size.height - height) / 2, parentBox.size.width - 16, height);
  }
}

/// Lo que suena, como lo cuenta la interfaz.
extension GotaItem on MediaItem {
  String get gotaArt => extras?['artPath'] as String? ?? '';
}
