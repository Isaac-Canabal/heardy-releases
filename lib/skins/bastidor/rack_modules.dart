import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/music_provider.dart';
import '../../providers/playlist_transitions_provider.dart';
import '../../providers/sync_provider.dart';
import '../../providers/period_statistics_controller.dart';
import '../../screens/equalizer_screen.dart';
import '../../screens/heardy_mixer_screen.dart';
import '../../screens/logic/lyrics_mixin.dart';
import '../../screens/logic/now_playing_mixin.dart';
import '../../screens/mixes_screen.dart';
import '../../screens/now_playing_screen.dart';
import '../../screens/playlist_transitions_screen.dart';
import '../../services/audio_effects_service.dart';
import '../../services/audio_player_handler.dart';
import '../../services/database_helper.dart';
import '../../services/equalizer.dart';
import '../../services/period_statistics.dart';
import '../../services/playback_speed_logic.dart';
import '../../services/statistics_labels.dart';
import '../../theme/app_theme.dart';
import '../../theme/area_colors.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/listening_today_link.dart';
import '../../widgets/playback_options_sheet.dart';
import '../../widgets/playlist_actions.dart';
import '../skin_page.dart';
import '../skin_strings.dart';
import 'bastidor_strings.dart';
import 'rack_folder.dart';
import 'rack_gauges.dart';
import 'rack_kit.dart';
import 'rack_layout.dart';
import 'rack_look.dart';
import 'rack_now.dart';

({SkinText name, SkinText body, IconData icon}) pieceInfo(RackPiece piece) => switch (piece) {
      RackPiece.cover => (name: BastidorStrings.cover, body: BastidorStrings.coverBody, icon: Icons.image_sharp),
      RackPiece.title => (name: BastidorStrings.title, body: BastidorStrings.titleBody, icon: Icons.title_sharp),
      RackPiece.transport =>
        (name: BastidorStrings.transport, body: BastidorStrings.transportBody, icon: Icons.play_arrow_sharp),
      RackPiece.wave => (name: BastidorStrings.wave, body: BastidorStrings.waveBody, icon: Icons.graphic_eq_sharp),
      RackPiece.dial => (name: BastidorStrings.dial, body: BastidorStrings.dialBody, icon: Icons.album_sharp),
      RackPiece.lyrics => (name: BastidorStrings.lyrics, body: BastidorStrings.lyricsBody, icon: Icons.lyrics_sharp),
      RackPiece.queue => (name: BastidorStrings.queue, body: BastidorStrings.queueBody, icon: Icons.queue_music_sharp),
      RackPiece.switches =>
        (name: BastidorStrings.switches, body: BastidorStrings.switchesBody, icon: Icons.toggle_on_sharp),
      RackPiece.eq => (name: BastidorStrings.eq, body: BastidorStrings.eqBody, icon: Icons.equalizer_sharp),
      RackPiece.sleep => (name: BastidorStrings.sleep, body: BastidorStrings.sleepBody, icon: Icons.bedtime_sharp),
      RackPiece.speed => (name: BastidorStrings.speed, body: BastidorStrings.speedBody, icon: Icons.speed_sharp),
      RackPiece.volume =>
        (name: BastidorStrings.volume, body: BastidorStrings.volumeBody, icon: Icons.volume_up_sharp),
      RackPiece.today => (name: BastidorStrings.today, body: BastidorStrings.todayBody, icon: Icons.today_sharp),
      RackPiece.week => (name: BastidorStrings.week, body: BastidorStrings.weekBody, icon: Icons.bar_chart_sharp),
      RackPiece.mixer => (name: BastidorStrings.mixer, body: BastidorStrings.mixerBody, icon: Icons.tune_sharp),
      RackPiece.link => (name: BastidorStrings.link, body: BastidorStrings.linkBody, icon: Icons.add_link_sharp),
      RackPiece.inbox => (name: BastidorStrings.inbox, body: BastidorStrings.inboxBody, icon: Icons.inbox_sharp),
      RackPiece.folder => (name: BastidorStrings.folder, body: BastidorStrings.pickFolder, icon: Icons.folder_sharp),
    };

/// El contenido de un módulo; ocupa todo lo que le dé la rejilla.
class RackModule extends StatelessWidget {
  final RackSlot slot;
  const RackModule({super.key, required this.slot});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: switch (slot.piece) {
          RackPiece.cover => const _CoverModule(),
          RackPiece.title => const _TitleModule(),
          RackPiece.transport => const _TransportModule(),
          RackPiece.wave => const _WaveModule(),
          RackPiece.dial => const _DialModule(),
          RackPiece.lyrics => const GuideTarget(GuideTargetId.lyrics, child: _LyricsModule()),
          RackPiece.queue => const _QueueModule(),
          RackPiece.switches => const _SwitchesModule(),
          RackPiece.eq => const _EqModule(),
          RackPiece.sleep => const _SleepModule(),
          RackPiece.speed => const _SpeedModule(),
          RackPiece.volume => const _VolumeModule(),
          RackPiece.today => const _TodayModule(),
          RackPiece.week => const _WeekModule(),
          RackPiece.mixer => const _MixerModule(),
          RackPiece.link => const _LinkModule(),
          RackPiece.inbox => const _InboxModule(),
          RackPiece.folder => _FolderModule(slot.playlistId!),
        },
      );
}

class _Label extends StatelessWidget {
  final String text;
  final Color color;
  const _Label(this.text, this.color);
  @override
  Widget build(BuildContext context) =>
      Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.label(color));
}

// --- Lo que suena -----------------------------------------------------------

class _CoverModule extends StatelessWidget {
  const _CoverModule();

  @override
  Widget build(BuildContext context) => RackPanel(
        sheet: RackSheet.well,
        child: NowBuilder(
          builder: (context, handler, item) => ClipRRect(
            borderRadius: BorderRadius.circular(RackLook.of(context).radius),
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 240),
              layoutBuilder: (current, previous) =>
                  Stack(fit: StackFit.expand, children: [...previous, if (current != null) current]),
              child: item == null
                  ? const _CoverIdle()
                  
                  : LayoutBuilder(
                      key: ValueKey(item.id),
                      builder: (context, box) {
                        // En un módulo muy alargado la portada se ve entera, no
                        // una tira.
                        final ratio = box.maxWidth / box.maxHeight;
                        final cover = SizedBox.expand(child: ItemCover(item: item));
                        return ratio > 1.35 || ratio < .74
                            ? Center(child: AspectRatio(aspectRatio: 1, child: cover))
                            : cover;
                      },
                    ),
            ),
          ),
        ),
      );
}

class _CoverIdle extends StatelessWidget {
  const _CoverIdle();
  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    return Center(child: Icon(Icons.album_sharp, size: 56, color: p.wellInk.withValues(alpha: .3)));
  }
}

class _TitleModule extends StatefulWidget {
  const _TitleModule();
  @override
  State<_TitleModule> createState() => _TitleModuleState();
}

class _TitleModuleState extends State<_TitleModule> with NowPlayingMixin {
  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final l10n = AppLocalizations.of(context)!;
    return RackPanel(
      child: NowBuilder(builder: (context, handler, item) {
        if (item == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(BastidorStrings.nothingPlaying.of(context),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.title(p.ink, size: 20)),
            ),
          );
        }
        final artist = item.artist ?? '';
        return LayoutBuilder(builder: (context, box) {
          final tall = box.maxHeight > 96;
          final keys = [
            RackKey(
              icon: Icons.playlist_add_sharp,
              tooltip: l10n.nowPlayingAddTooltip,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              height: 44,
              onPressed: () => addCurrentToPlaylist(item),
            ),
            RackKey(
              key: const Key('bastidor_player_options'),
              icon: Icons.more_horiz_sharp,
              tooltip: BastidorStrings.more.of(context),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              height: 44,
              onPressed: () => showPlayerOptions(this.context, handler),
            ),
          ];
          final beside = box.maxWidth >= 230;
          final room = box.maxHeight - (beside ? 8 : 62) - MediaQuery.textScalerOf(context).scale(18);
          final twoLines = tall && room >= MediaQuery.textScalerOf(context).scale(24) * 2.1;
          final names = Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  item.title,
                  maxLines: twoLines ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: RackType.title(p.ink, size: tall ? (beside ? 24 : 21) : 20),
                ),
              ),
              if (artist.isNotEmpty)
                InkWell(
                  onTap: openingArtist ? null : () => openArtist(artist),
                  child: Text(artist,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.body(p.ink2, size: 14)),
                ),
            ],
          );
          // En dos columnas no caben el nombre y las teclas en la misma fila.
          if (!beside) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: tall
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: names),
                      Row(children: [if (box.maxWidth > 118) ...[keys[0], const SizedBox(width: 6)], keys[1]]),
                    ])
                  : Row(children: [Expanded(child: names), if (box.maxWidth > 130) keys[1]]),
            );
          }
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
            child: Row(children: [
              Expanded(child: names),
              const SizedBox(width: 8),
              keys[0],
              const SizedBox(width: 6),
              keys[1],
            ]),
          );
        });
      }),
    );
  }
}

class _TransportModule extends StatelessWidget {
  const _TransportModule();

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    return RackPanel(
      child: LayoutBuilder(builder: (context, box) {
        final pad = box.maxHeight < 70 ? 5.0 : 9.0;
        final height = (box.maxHeight - pad * 2).clamp(44.0, 96.0);
        final icon = (height * .46).clamp(24.0, 40.0);
        final seek = box.maxWidth >= 300;
        Widget key(IconData i, SkinText tip, VoidCallback onTap, {int flex = 2, double? size}) => Expanded(
              flex: flex,
              child: RackKey(
                icon: i,
                tooltip: tip.of(context),
                height: height,
                iconSize: size ?? icon * .85,
                padding: EdgeInsets.zero,
                onPressed: onTap,
              ),
            );
        const gap = SizedBox(width: 6);
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: pad, vertical: pad),
          child: Row(children: [
            if (seek) ...[
              key(Icons.replay_10_sharp, BastidorStrings.back10,
                  () => handler.seekRelative(const Duration(seconds: -10)), size: icon * .7),
              gap,
            ],
            key(Icons.skip_previous_sharp, BastidorStrings.previous, handler.skipToPrevious),
            gap,
            Expanded(flex: 3, child: PlayKey(height: height, iconSize: icon, padding: EdgeInsets.zero)),
            gap,
            key(Icons.skip_next_sharp, BastidorStrings.next, handler.skipToNext),
            if (seek) ...[
              gap,
              key(Icons.forward_10_sharp, BastidorStrings.forward10,
                  () => handler.seekRelative(const Duration(seconds: 10)), size: icon * .7),
            ],
          ]),
        );
      }),
    );
  }
}

class _WaveModule extends StatefulWidget {
  const _WaveModule();
  @override
  State<_WaveModule> createState() => _WaveModuleState();
}

class _WaveModuleState extends State<_WaveModule> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final l10n = AppLocalizations.of(context)!;
    return RackPanel(
      sheet: RackSheet.well,
      child: NowBuilder(builder: (context, handler, item) {
        final total = item?.duration ?? Duration.zero;
        if (item == null) return CustomPaint(painter: _WavePainter(null, 0, 0, p));
        void scrub(double x, double w) => setState(() => _drag = (x / w).clamp(0, 1));
        void commit() {
          final at = _drag;
          if (at == null) return;
          setState(() => _drag = null);
          if (total > Duration.zero) handler.seek(total * at);
        }

        return WaveformPeaks(
          mediaItem: item,
          builder: (context, peaks) => StreamBuilder<int>(
            stream: handler.player.positionStream.map((d) => d.inMilliseconds ~/ 250).distinct(),
            initialData: handler.player.position.inMilliseconds ~/ 250,
            builder: (context, snapshot) {
              final heard = Duration(milliseconds: (snapshot.data ?? 0) * 250);
              final fraction = total.inMilliseconds == 0 ? 0.0 : heard.inMilliseconds / total.inMilliseconds;
              final shown = _drag == null ? heard : total * _drag!;
              return LayoutBuilder(builder: (context, box) {
                final low = box.maxHeight < 76;
                final time = RackType.digits(p.wellInk, size: 13);
                final wave = Semantics(
                  slider: true,
                  label: l10n.nowPlayingSeekLabel,
                  value: l10n.nowPlayingSeekValue(clock(shown), clock(total)),
                  increasedValue: clock(shown + const Duration(seconds: 10)),
                  decreasedValue: clock(shown - const Duration(seconds: 10)),
                  onIncrease: () => handler.seekRelative(const Duration(seconds: 10)),
                  onDecrease: () => handler.seekRelative(const Duration(seconds: -10)),
                  child: LayoutBuilder(
                    builder: (context, area) => GestureDetector(
                      key: const Key('bastidor_wave'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => scrub(d.localPosition.dx, area.maxWidth),
                      onTapUp: (_) => commit(),
                      onTapCancel: () => setState(() => _drag = null),
                      onHorizontalDragStart: (d) => scrub(d.localPosition.dx, area.maxWidth),
                      onHorizontalDragUpdate: (d) => scrub(d.localPosition.dx, area.maxWidth),
                      onHorizontalDragEnd: (_) => commit(),
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _WavePainter(peaks, _drag ?? fraction, spineHue(item.title), p),
                        ),
                      ),
                    ),
                  ),
                );
                if (low) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Row(children: [
                      Text(clock(shown), style: time),
                      const SizedBox(width: 8),
                      Expanded(child: wave),
                      const SizedBox(width: 8),
                      Text(clock(total), style: time),
                    ]),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                  child: Column(children: [
                    Expanded(child: wave),
                    const SizedBox(height: 4),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text(clock(shown), style: time),
                      Text(clock(total), style: time),
                    ]),
                  ]),
                );
              });
            },
          ),
        );
      }),
    );
  }
}

class _WavePainter extends CustomPainter {
  /// null sin onda: una regla lisa, que también sirve para avanzar.
  final Uint8List? peaks;
  final double fraction;
  final double seed;
  final RackPaint p;
  const _WavePainter(this.peaks, this.fraction, this.seed, this.p);

  @override
  void paint(Canvas canvas, Size size) {
    const slot = 5.0, bar = 3.0;
    final count = math.max(1, size.width ~/ slot);
    final paint = Paint();
    final data = peaks;
    final heardX = size.width * fraction;
    for (var i = 0; i < count; i++) {
      double level;
      if (data == null || data.isEmpty) {
        level = i % 8 == 0 ? .34 : .16;
      } else {
        final from = i * data.length ~/ count, to = math.max(from + 1, (i + 1) * data.length ~/ count);
        var peak = 0;
        for (var j = from; j < to && j < data.length; j++) {
          peak = math.max(peak, data[j]);
        }
        level = math.max(.05, peak / 255);
      }
      final h = level * size.height;
      final x = i * slot;
      paint.color = x < heardX ? p.lamp : p.wellInk.withValues(alpha: .32);
      canvas.drawRect(Rect.fromLTWH(x, (size.height - h) / 2, bar, h), paint);
    }
    if (fraction > 0 && size.height > 40) {
      canvas.drawRect(Rect.fromLTWH(heardX.clamp(0, size.width - 2), 0, 2, size.height), Paint()..color = p.wellInk);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.peaks != peaks || old.fraction != fraction || old.p != p;
}

/// Se queda con el gesto desde que se apoya el dedo, para que la pantalla no se
/// desplace debajo. Sólo en controles que se giran o se arrastran.
class EagerPan extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _DialModule extends StatefulWidget {
  const _DialModule();
  @override
  State<_DialModule> createState() => _DialModuleState();
}

class _DialModuleState extends State<_DialModule> {
  /// Una vuelta entera son 60 segundos.
  double? _target;
  double _last = 0;

  double _angle(Offset at, double side) {
    final v = at - Offset(side / 2, side / 2);
    return math.atan2(v.dy, v.dx);
  }

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final p = look.paint;
    return RackPanel(
      sheet: RackSheet.well,
      padding: const EdgeInsets.all(8),
      child: NowBuilder(builder: (context, handler, item) {
        final total = (item?.duration ?? Duration.zero).inMilliseconds / 1000;
        return Column(children: [
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final side = math.min(box.maxWidth, box.maxHeight);
              return Center(
                child: RawGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  gestures: item == null
                      ? const {}
                      : {
                          EagerPan: GestureRecognizerFactoryWithHandlers<EagerPan>(EagerPan.new, (r) {
                            r
                              ..onStart = (d) {
                                _last = _angle(d.localPosition, side);
                                setState(() => _target = handler.player.position.inMilliseconds / 1000);
                              }
                              ..onUpdate = (d) {
                                final now = _angle(d.localPosition, side);
                                var turn = now - _last;
                                if (turn > math.pi) turn -= 2 * math.pi;
                                if (turn < -math.pi) turn += 2 * math.pi;
                                _last = now;
                                setState(() => _target =
                                    ((_target ?? 0) + turn / (2 * math.pi) * 60).clamp(0, total).toDouble());
                              }
                              ..onEnd = (_) {
                                final to = _target;
                                setState(() => _target = null);
                                if (to != null) handler.seek(Duration(milliseconds: (to * 1000).round()));
                              };
                          }),
                        },
                  child: StreamBuilder<int>(
                    stream: handler.player.positionStream.map((d) => d.inMilliseconds ~/ 250).distinct(),
                    initialData: handler.player.position.inMilliseconds ~/ 250,
                    builder: (context, snapshot) {
                      final at = _target ?? (snapshot.data ?? 0) / 4;
                      return Semantics(
                        slider: true,
                        label: BastidorStrings.dial.of(context),
                        value: clockOf(at.round()),
                        increasedValue: clockOf(at.round() + 10),
                        decreasedValue: clockOf(math.max(0, at.round() - 10)),
                        onIncrease: () => handler.seekRelative(const Duration(seconds: 10)),
                        onDecrease: () => handler.seekRelative(const Duration(seconds: -10)),
                        child: SizedBox.square(
                          dimension: side,
                          child: CustomPaint(
                            painter: _DialPainter(at, total == 0 ? 0 : at / total, p),
                            child: Center(
                              child: ExcludeSemantics(
                                child: Text(clockOf(at.floor()),
                                    textScaler: TextScaler.noScaling,
                                    style: RackType.digits(p.wellInk, size: math.max(12, side * .12))),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 6),
          Row(children: [
            for (final s in const [-10, 10]) ...[
              if (s > 0) const SizedBox(width: 6),
              Expanded(
                child: RackKey(
                  label: s > 0 ? '+10 s' : '−10 s',
                  tooltip: (s > 0 ? BastidorStrings.forward10 : BastidorStrings.back10).of(context),
                  onWell: true,
                  height: 44,
                  padding: EdgeInsets.zero,
                  onPressed: () => handler.seekRelative(Duration(seconds: s)),
                ),
              ),
            ],
          ]),
        ]);
      }),
    );
  }
}

class _DialPainter extends CustomPainter {
  final double seconds, fraction;
  final RackPaint p;
  const _DialPainter(this.seconds, this.fraction, this.p);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final u = size.width / 200;
    final ring = Rect.fromCircle(center: c, radius: 88 * u);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10 * u;
    canvas.drawCircle(c, 88 * u, stroke..color = p.wellInk.withValues(alpha: .14));
    canvas.drawArc(ring, -math.pi / 2, 2 * math.pi * fraction.clamp(0, 1), false, stroke..color = p.lamp);
    canvas.drawCircle(c, 74 * u, Paint()..color = p.key);
    canvas.drawCircle(
        c,
        73 * u,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * u
          ..color = p.keyLip);
    final a = seconds / 60 * 2 * math.pi - math.pi / 2;
    canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * 54 * u, 11 * u, Paint()..color = p.keyLip);
    canvas.drawCircle(c, 37 * u, Paint()..color = p.well);
  }

  @override
  bool shouldRepaint(_DialPainter old) => old.seconds != seconds || old.fraction != fraction || old.p != p;
}

// --- Letra y cola -----------------------------------------------------------

class _LyricsModule extends StatelessWidget {
  const _LyricsModule();
  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    return RackPanel(
      sheet: RackSheet.well,
      child: NowBuilder(
        builder: (context, handler, item) => item == null
            ? Center(child: _Label(BastidorStrings.lyrics.of(context), p.wellInk2))
            : RackLyrics(item: item, handler: handler),
      ),
    );
  }
}

/// La letra en un hueco. Muy baja sólo enseña la línea que suena.
class RackLyrics extends StatefulWidget {
  final MediaItem item;
  final AudioPlayerHandler handler;
  const RackLyrics({super.key, required this.item, required this.handler});
  @override
  State<RackLyrics> createState() => _RackLyricsState();
}

class _RackLyricsState extends State<RackLyrics> with LyricsMixin, NowPlayingMixin {
  @override
  MediaItem get lyricsInitialItem => widget.item;
  @override
  AudioPlayerHandler get lyricsHandler => widget.handler;

  void _open() => showLyricsSheet(context, widget.handler, lyricsItem, AppTheme.primary);

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final l10n = AppLocalizations.of(context)!;
    return LayoutBuilder(builder: (context, box) {
      if (box.maxHeight < 110) return _strip(p, l10n);
      final large = box.maxHeight > 330 && box.maxWidth > 300;
      return Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 2, 0),
          child: Row(children: [
            Expanded(child: _Label(BastidorStrings.lyrics.of(context), p.wellInk2)),
            if (lyricsText != null && mixSources == null)
              isTranslating
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                  : IconButton(
                      tooltip: BastidorStrings.translate.of(context),
                      isSelected: showTranslation,
                      icon: Icon(Icons.translate_sharp, size: 20, color: showTranslation ? p.lamp : p.wellInk2),
                      onPressed: toggleTranslation,
                    ),
            IconButton(
              tooltip: BastidorStrings.lyricsFull.of(context),
              icon: Icon(Icons.open_in_full_sharp, size: 20, color: p.wellInk2),
              onPressed: _open,
            ),
          ]),
        ),
        Expanded(child: _body(p, l10n, large)),
      ]);
    });
  }

  Widget _strip(RackPaint p, AppLocalizations l10n) {
    final line = activeLine >= 0 && activeLine < lyricLines.length ? lyricLines[activeLine].text.trim() : '';
    final String text;
    if (lyricsLoading) {
      text = BastidorStrings.lyricsWait.of(context);
    } else if (lyricsText == null && mixSources == null) {
      text = l10n.lyricsUnavailable;
    } else {
      text = line.isEmpty ? BastidorStrings.lyricsFull.of(context) : line;
    }
    return InkWell(
      onTap: _open,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Row(children: [
          Expanded(
            child: Text(text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: line.isEmpty ? RackType.body(p.wellInk2, size: 15) : RackType.row(p.lamp, size: 18)),
          ),
          Icon(Icons.expand_less_sharp, color: p.wellInk2, size: 22),
        ]),
      ),
    );
  }

  Widget _body(RackPaint p, AppLocalizations l10n, bool large) {
    if (lyricsLoading) return const Center(child: SizedBox.square(dimension: 26, child: CircularProgressIndicator(strokeWidth: 3)));
    if (mixSources != null) {
      return Center(
        child: RackKey(label: BastidorStrings.lyricsFull.of(context), onWell: true, onPressed: _open),
      );
    }
    final text = lyricsText;
    if (text == null) {
      return Center(child: Text(l10n.lyricsUnavailable, style: RackType.body(p.wellInk2, size: 15)));
    }
    final size = large ? 23.0 : 18.0;
    final colors = LyricsColors(active: p.lamp, inactive: p.wellInk2, plain: p.wellInk, translation: p.wellInk2);
    Widget translated(int i) => showTranslation &&
            translatedLines != null &&
            i < translatedLines!.length &&
            translatedLines![i].trim().isNotEmpty
        ? Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(translatedLines![i], style: RackType.body(p.wellInk2, size: size - 5)),
          )
        : const SizedBox.shrink();
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n is UserScrollNotification) {
          userScrolling = true;
          lastScrollTime = DateTime.now();
        }
        return true;
      },
      child: lyricLines.isEmpty
          ? Builder(builder: (context) {
              final lines = text.split('\n');
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                itemCount: lines.length,
                itemBuilder: (context, i) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(lines[i], style: RackType.body(p.wellInk, size: size - 3)),
                    translated(i),
                  ]),
                ),
              );
            })
          : ListView.builder(
              controller: lyricsScroll,
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 40),
              itemCount: lyricLines.length,
              itemBuilder: (context, i) {
                final on = i == activeLine;
                return InkWell(
                  key: lyricKeys[i],
                  onTap: () {
                    widget.handler.seek(lyricLines[i].time);
                    setState(() {
                      activeLine = i;
                      userScrolling = false;
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      DefaultTextStyle(
                        style: RackType.row(on ? p.lamp : p.wellInk2, size: size),
                        child: buildLineText(i, lyricLines[i], on, colors),
                      ),
                      translated(i),
                    ]),
                  ),
                );
              },
            ),
    );
  }
}

class _QueueModule extends StatefulWidget {
  const _QueueModule();
  @override
  State<_QueueModule> createState() => _QueueModuleState();
}

class _QueueModuleState extends State<_QueueModule> with NowPlayingMixin {
  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final handler = context.read<AudioPlayerHandler>();
    return RackPanel(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 2, 0),
          child: Row(children: [
            Expanded(child: _Label(BastidorStrings.queue.of(context), p.ink2)),
            IconButton(
              tooltip: AppLocalizations.of(context)!.queueTitle,
              icon: Icon(Icons.open_in_full_sharp, size: 20, color: p.ink2),
              onPressed: () => showQueueSheet(context, handler),
            ),
          ]),
        ),
        Expanded(child: QueueBottomSheet(audioHandler: handler, embedded: true)),
      ]),
    );
  }
}

// --- Mandos -----------------------------------------------------------------

class _SwitchesModule extends StatefulWidget {
  const _SwitchesModule();
  @override
  State<_SwitchesModule> createState() => _SwitchesModuleState();
}

class _SwitchesModuleState extends State<_SwitchesModule> {
  String? _loadedFor;

  /// Las transiciones son de la playlist que suena; su estado se lee una vez.
  void _track(String? playlistId) {
    if (playlistId == null || playlistId == _loadedFor) return;
    _loadedFor = playlistId;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final transitions = context.read<PlaylistTransitionsProvider>();
      try {
        final songs = await DatabaseHelper.instance.getSongsForPlaylist(playlistId);
        if (mounted) await transitions.load(playlistId, songs);
      } catch (e) {
        debugPrint('Bastidor: transiciones no disponibles (${e.runtimeType})');
      }
    });
  }

  Future<void> _openTransitions(String playlistId) async {
    final music = context.read<MusicProvider>();
    final songs = await DatabaseHelper.instance.getSongsForPlaylist(playlistId);
    if (!mounted) return;
    final name = music.playlists.where((p) => p.id == playlistId).firstOrNull?.name ?? '';
    Navigator.of(context).push(PlaylistTransitionsScreen.route(playlistId: playlistId, playlistName: name, songs: songs));
  }

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    return RackPanel(
      padding: const EdgeInsets.all(5),
      child: NowBuilder(builder: (context, handler, item) {
        final playlistId = item?.extras?['playlist_id'] as String?;
        final local = playlistId != null &&
            context.select<MusicProvider, bool>((m) => m.playlists.any((p) => p.id == playlistId && !p.isOnline));
        if (local) _track(playlistId);
        final blending =
            local && context.select<PlaylistTransitionsProvider, bool>((t) => t.isEnabled(playlistId));
        final sleeping = handler.isSleepTimerActive;
        return PlaybackBuilder(builder: (context, state) {
          final shuffle = state.shuffleMode == AudioServiceShuffleMode.all;
          final repeat = state.repeatMode;
          return LayoutBuilder(builder: (context, box) {
            final vertical = box.maxHeight > box.maxWidth;
            final count = vertical ? math.min(4, box.maxHeight ~/ 48) : math.min(4, box.maxWidth ~/ 48);
            final rows = vertical ? box.maxHeight / count : box.maxHeight;
            final wide = !vertical && box.maxWidth / count >= 76;
            final label = look.showLabels && rows >= 48 && (vertical ? box.maxWidth >= 64 : wide);
            Widget key(IconData icon, String name, bool on, VoidCallback? tap, {VoidCallback? hold, String? tip}) =>
                RackKey(
                  icon: icon,
                  label: label ? name : null,
                  tooltip: tip ?? name,
                  vertical: true,
                  iconSize: 20,
                  height: 44,
                  padding: EdgeInsets.zero,
                  on: on,
                  onPressed: tap,
                  onLongPress: hold,
                );
            final keys = [
              key(Icons.shuffle_sharp, BastidorStrings.shuffle.of(context), shuffle,
                  () => handler.setShuffleMode(shuffle ? AudioServiceShuffleMode.none : AudioServiceShuffleMode.all)),
              key(
                repeat == AudioServiceRepeatMode.one ? Icons.repeat_one_sharp : Icons.repeat_sharp,
                (repeat == AudioServiceRepeatMode.one ? BastidorStrings.repeatOne : BastidorStrings.repeat).of(context),
                repeat != AudioServiceRepeatMode.none,
                () => handler.setRepeatMode(switch (repeat) {
                  AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
                  AudioServiceRepeatMode.all => AudioServiceRepeatMode.one,
                  _ => AudioServiceRepeatMode.none,
                }),
              ),
              key(
                Icons.join_inner_sharp,
                BastidorStrings.transition.of(context),
                blending,
                local ? () => context.read<PlaylistTransitionsProvider>().setEnabled(playlistId, !blending) : null,
                hold: local ? () => _openTransitions(playlistId) : null,
              ),
              key(Icons.bedtime_sharp, BastidorStrings.sleep.of(context), sleeping,
                  () => showSleepTimerPicker(this.context, handler)),
            ].take(math.max(1, count)).toList();
            return Flex(
              direction: vertical ? Axis.vertical : Axis.horizontal,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, k) in keys.indexed) ...[
                  if (i > 0) const SizedBox(width: 4, height: 4),
                  Expanded(child: k),
                ],
              ],
            );
          });
        });
      }),
    );
  }
}

/// Un valor con su nombre, que se toca para cambiarlo.
class _ValueTile extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final bool lit;
  final VoidCallback onTap;
  const _ValueTile(
      {required this.icon, required this.label, required this.value, required this.lit, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    return RackPanel(
      sheet: RackSheet.well,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: LayoutBuilder(
              builder: (context, box) => Row(children: [
                if (box.maxWidth > 104) ...[
                  Icon(icon, size: 20, color: lit ? p.lamp : p.wellInk2),
                  const SizedBox(width: 9),
                ],
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(label, style: RackType.label(p.wellInk2)),
                        const SizedBox(height: 2),
                        Text(value, style: RackType.digits(lit ? p.lamp : p.wellInk, size: 18)),
                      ],
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _SleepModule extends StatelessWidget {
  const _SleepModule();
  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    final l10n = AppLocalizations.of(context)!;
    return ValueListenableBuilder<int?>(
      valueListenable: handler.sleepTracksRemaining,
      builder: (context, tracks, _) => StreamBuilder<Duration?>(
        stream: handler.sleepTimerStream,
        initialData: handler.sleepTimerRemainingNow,
        builder: (context, snapshot) {
          final left = snapshot.data;
          final active = tracks != null || left != null;
          return _ValueTile(
            icon: Icons.bedtime_sharp,
            label: BastidorStrings.sleep.of(context),
            value: tracks != null
                ? l10n.sleepTracksChip(tracks)
                : left != null
                    ? clock(left)
                    : BastidorStrings.off.of(context),
            lit: active,
            onTap: () => active ? handler.cancelSleepTimer() : showSleepTimerPicker(context, handler),
          );
        },
      ),
    );
  }
}

class _SpeedModule extends StatelessWidget {
  const _SpeedModule();
  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    return StreamBuilder<double>(
      stream: handler.player.speedStream,
      initialData: handler.player.speed,
      builder: (context, snapshot) {
        final speed = snapshot.data ?? 1;
        return _ValueTile(
          icon: Icons.speed_sharp,
          label: BastidorStrings.speed.of(context),
          value: playbackRateLabel(speed),
          lit: speed != 1,
          onTap: () => showPlaybackSpeedSheet(context, handler),
        );
      },
    );
  }
}

class _VolumeModule extends StatefulWidget {
  const _VolumeModule();
  @override
  State<_VolumeModule> createState() => _VolumeModuleState();
}

class _VolumeModuleState extends State<_VolumeModule> {
  double _audible = 1;

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final handler = context.read<AudioPlayerHandler>();
    return RackPanel(
      padding: const EdgeInsets.fromLTRB(6, 2, 12, 2),
      child: ValueListenableBuilder<double>(
        valueListenable: handler.volume,
        builder: (context, volume, _) {
          if (volume > 0) _audible = volume;
          return Row(children: [
            IconButton(
              tooltip: BastidorStrings.volume.of(context),
              icon: Icon(volume == 0 ? Icons.volume_off_sharp : Icons.volume_up_sharp, color: p.ink),
              onPressed: () => handler.setVolume(volume == 0 ? _audible : 0),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderThemeData(
                  trackHeight: 6,
                  activeTrackColor: p.ink,
                  inactiveTrackColor: p.ink.withValues(alpha: .25),
                  thumbColor: p.needle,
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                  thumbShape: const _FaderShape(),
                ),
                child: Slider(
                  value: volume.clamp(0, 1),
                  label: BastidorStrings.volume.of(context),
                  onChanged: handler.setVolume,
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// El mando de un potenciómetro deslizante.
class _FaderShape extends SliderComponentShape {
  const _FaderShape();
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(14, 26);

  @override
  void paint(PaintingContext context, Offset center,
      {required Animation<double> activationAnimation,
      required Animation<double> enableAnimation,
      required bool isDiscrete,
      required TextPainter labelPainter,
      required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required TextDirection textDirection,
      required double value,
      required double textScaleFactor,
      required Size sizeWithOverflow}) {
    final r = Rect.fromCenter(center: center, width: 14, height: 26);
    context.canvas
      ..drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), Paint()..color = sliderTheme.thumbColor!)
      ..drawRect(Rect.fromCenter(center: center, width: 2, height: 26), Paint()..color = const Color(0x88FFFFFF));
  }
}

class _EqModule extends StatelessWidget {
  const _EqModule();

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final l10n = AppLocalizations.of(context)!;
    final fx = context.watch<AudioEffectsService>();
    final presets = EqualizerPreset.values.where((e) => e != EqualizerPreset.personalizado).toList();
    void step(int by) {
      final at = presets.indexOf(fx.equalizerPreset);
      fx.selectEqualizerPreset(presets[(math.max(at, by > 0 ? -1 : 0) + by) % presets.length]);
    }

    void open() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EqualizerScreen()));
    return RackPanel(
      sheet: RackSheet.well,
      padding: const EdgeInsets.all(8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: _Label(BastidorStrings.eq.of(context), p.wellInk2),
            ),
          ),
          Semantics(
            label: l10n.equalizerEnable,
            child: Switch(
              value: fx.equalizerEnabled,
              activeThumbColor: p.well,
              activeTrackColor: p.lamp,
              inactiveThumbColor: p.wellInk2,
              inactiveTrackColor: p.well,
              trackOutlineColor: WidgetStatePropertyAll(p.wellInk2),
              onChanged: fx.setEqualizerEnabled,
            ),
          ),
        ]),
        Expanded(
          child: Semantics(
            button: true,
            label: l10n.equalizerTitle,
            child: InkWell(
              onTap: open,
              child: RepaintBoundary(
                child: CustomPaint(painter: _EqPainter(fx.equalizerGains, fx.equalizerEnabled, p)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          RackKey(
            icon: Icons.chevron_left_sharp,
            tooltip: BastidorStrings.presetPrevious.of(context),
            onWell: true,
            height: 44,
            padding: EdgeInsets.zero,
            onPressed: () => step(-1),
          ),
          Expanded(
            child: Text(
              equalizerPresetLabel(l10n, fx.equalizerPreset),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RackType.row(p.wellInk, size: 17),
            ),
          ),
          RackKey(
            icon: Icons.chevron_right_sharp,
            tooltip: BastidorStrings.presetNext.of(context),
            onWell: true,
            height: 44,
            padding: EdgeInsets.zero,
            onPressed: () => step(1),
          ),
        ]),
      ]),
    );
  }
}

class _EqPainter extends CustomPainter {
  final List<double> gains;
  final bool on;
  final RackPaint p;
  const _EqPainter(this.gains, this.on, this.p);

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / gains.length;
    final mid = size.height / 2;
    final rail = Paint()..color = p.wellInk.withValues(alpha: .14);
    final level = Paint()..color = on ? p.lamp : p.wellInk2;
    canvas.drawRect(Rect.fromLTWH(0, mid - .5, size.width, 1), rail);
    for (var i = 0; i < gains.length; i++) {
      final x = slot * (i + .5);
      final y = mid - gains[i] / 12 * (mid - 8);
      canvas.drawRect(Rect.fromLTWH(x - 1.5, 4, 3, size.height - 8), rail);
      canvas.drawRect(Rect.fromLTRB(x - 1.5, math.min(mid, y), x + 1.5, math.max(mid, y)), level);
      canvas.drawRect(Rect.fromCenter(center: Offset(x, y), width: math.min(18, slot * .66), height: 7), level);
    }
  }

  @override
  bool shouldRepaint(_EqPainter old) => old.gains != gains || old.on != on || old.p != p;
}

// --- Escucha ----------------------------------------------------------------

class _TodayModule extends StatelessWidget {
  const _TodayModule();
  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    return RackPanel(
      sheet: RackSheet.well,
      child: Semantics(
        button: true,
        label: BastidorStrings.today.of(context),
        child: InkWell(
          onTap: () => openStatistics(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: ListeningToday(
              builder: (context, seconds) => LayoutBuilder(
                builder: (context, box) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (look.showLabels && box.maxHeight > 74) ...[
                      _Label(BastidorStrings.today.of(context), look.paint.wellInk2),
                      const SizedBox(height: 4),
                    ],
                    Flexible(child: DrumTime(seconds: seconds ?? 0, height: 34)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un periodo de estadísticas que se recarga al sincronizar.
class StatsLoader extends StatefulWidget {
  final StatsPeriod period;
  final Widget Function(BuildContext context, PeriodStatisticsController stats) builder;
  const StatsLoader({super.key, required this.period, required this.builder});
  @override
  State<StatsLoader> createState() => _StatsLoaderState();
}

class _StatsLoaderState extends State<StatsLoader> {
  late final _stats = PeriodStatisticsController(period: widget.period)..load();
  int? _revision;

  @override
  void dispose() {
    _stats.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final revision = context.select<SyncProvider?, int>((s) => s?.historyRevision ?? 0);
    if (_revision != null && _revision != revision) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _stats.load();
      });
    }
    _revision = revision;
    return ListenableBuilder(listenable: _stats, builder: (context, _) => widget.builder(context, _stats));
  }
}

class _WeekModule extends StatelessWidget {
  const _WeekModule();
  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final l10n = AppLocalizations.of(context)!;
    return RackPanel(
      sheet: RackSheet.well,
      child: InkWell(
        onTap: () => openStatistics(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 6),
          child: StatsLoader(
            period: StatsPeriod.week,
            builder: (context, stats) {
              final data = stats.data;
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '${BastidorStrings.week.of(context)}  ', style: RackType.label(p.wellInk2)),
                    TextSpan(
                        text: data == null ? '' : '${data.totalSeconds ~/ 3600} h ${data.totalSeconds % 3600 ~/ 60} min',
                        style: RackType.digits(p.wellInk, size: 14)),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => data == null
                        ? const SizedBox.shrink()
                        : LedBars(
                            values: data.barSeconds,
                            selected: data.isCurrent ? DateTime.now().weekday - 1 : null,
                            axis: (i) => weekdayInitial(l10n, i),
                            describe: (i) => statsBarLabel(l10n, data, i),
                            height: box.maxHeight,
                            showScale: box.maxWidth > 240,
                          ),
                  ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

// --- Accesos ----------------------------------------------------------------

class _KeyPair extends StatelessWidget {
  final (IconData, SkinText, VoidCallback) first, second;
  const _KeyPair(this.first, this.second);

  @override
  Widget build(BuildContext context) => RackPanel(
        padding: const EdgeInsets.all(5),
        child: LayoutBuilder(builder: (context, box) {
          final room = box.maxWidth >= 230;
          return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (icon, text, tap) in [first, second]) ...[
              if (icon == second.$1) const SizedBox(width: 5),
              Expanded(
                child: RackKey(
                  icon: icon,
                  label: room ? text.of(context) : null,
                  tooltip: text.of(context),
                  height: 44,
                  onPressed: tap,
                ),
              ),
            ],
          ]);
        }),
      );
}

class _MixerModule extends StatelessWidget {
  const _MixerModule();
  @override
  Widget build(BuildContext context) => _KeyPair(
        (Icons.tune_sharp, BastidorStrings.mixer, () => Navigator.of(context).push(HeardyMixerScreen.route())),
        (Icons.album_sharp, BastidorStrings.mixes, () => Navigator.of(context).push(MixesScreen.route())),
      );
}

class _LinkModule extends StatelessWidget {
  const _LinkModule();
  @override
  Widget build(BuildContext context) {
    void go(SkinPage page) {
      final shell = SkinShellScope.maybeOf(context);
      if (shell != null) return shell.selectPage(page);
      Navigator.of(context).popUntil((r) => r.isFirst);
    }

    return _KeyPair(
      (Icons.add_link_sharp, BastidorStrings.paste, () => go(SkinPage.add)),
      (Icons.radio_sharp, BastidorStrings.tuner, () => go(SkinPage.explore)),
    );
  }
}

class _InboxModule extends StatelessWidget {
  const _InboxModule();
  @override
  Widget build(BuildContext context) {
    final count = context.select<MusicProvider, int>((m) => m.inboxCount);
    return _ValueTile(
      icon: Icons.inbox_sharp,
      label: BastidorStrings.inboxWaiting.of(context),
      value: '$count',
      lit: count > 0,
      onTap: () => SkinShellScope.maybeOf(context)?.selectPage(SkinPage.inbox),
    );
  }
}

class _FolderModule extends StatelessWidget {
  final String playlistId;
  const _FolderModule(this.playlistId);

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final playlist = context
        .select<MusicProvider, Object?>((m) => m.playlists.where((e) => e.id == playlistId).firstOrNull);
    if (playlist == null) {
      return RackPanel(
        padding: const EdgeInsets.all(10),
        child: Text(BastidorStrings.folderGone.of(context), style: RackType.body(p.ink2)),
      );
    }
    final folder = context.read<MusicProvider>().playlists.firstWhere((e) => e.id == playlistId);
    void open() {
      final shell = SkinShellScope.maybeOf(context);
      shell == null
          ? Navigator.of(context).pushNamed('/playlist', arguments: playlistId)
          : shell.openPlaylist(playlistId);
    }

    return RackPanel(
      child: FolderBuilder(
        playlist: folder,
        builder: (context, contents) => LayoutBuilder(builder: (context, box) {
          final strip = box.maxHeight - 106;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: InkWell(
                onTap: open,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (strip >= 26)
                    NowBuilder(
                      builder: (context, _, item) => SpineStrip(
                          spines: contents?.spines ?? const [], playingId: item?.id, height: math.min(70, strip)),
                    ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(folder.name,
                            maxLines: 2, overflow: TextOverflow.ellipsis, style: RackType.row(p.ink, size: 17)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 7),
              child: RackKey(
                icon: Icons.play_arrow_sharp,
                tooltip: '${BastidorStrings.play.of(context)}: ${folder.name}',
                height: 44,
                onPressed: (contents?.spines.isEmpty ?? true) ? null : () => playWholePlaylist(context, folder),
              ),
            ),
          ]);
        }),
      ),
    );
  }
}
