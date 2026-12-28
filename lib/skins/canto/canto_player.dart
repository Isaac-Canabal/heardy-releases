import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/settings_provider.dart';
import '../../screens/logic/now_playing_mixin.dart';
import '../../screens/now_playing_screen.dart' show QueueBottomSheet;
import '../../services/audio_player_handler.dart';
import '../../services/desktop_mini_mode_service.dart';
import '../../widgets/desktop_playback_bar.dart' show DesktopVolumeControl;
import '../../widgets/guide_target.dart';
import '../skin_page.dart';
import 'canto_lettering.dart';
import 'canto_lyrics.dart';
import 'canto_options.dart';
import 'canto_strings.dart';
import 'canto_widgets.dart';

enum _Side { cover, lyrics, queue }

/// La canción en la mano: funda por delante y letra por detrás. En el móvil es
/// una ruta; en el escritorio ([embedded]) vive fija a la derecha.
class CantoPlayer extends StatefulWidget {
  final bool embedded;
  const CantoPlayer({super.key, this.embedded = false});

  @override
  State<CantoPlayer> createState() => _CantoPlayerState();
}

class _CantoPlayerState extends State<CantoPlayer> with SingleTickerProviderStateMixin, NowPlayingMixin {
  late _Side _side;
  late final AnimationController _flip;
  bool _seekButtons = false;

  @override
  void initState() {
    super.initState();
    _side = CantoLook.read(context).hand == CantoHand.cartel ? _Side.lyrics : _Side.cover;
    _flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 460), value: _side == _Side.lyrics ? 1 : 0);
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  void _show(_Side side) {
    setState(() => _side = side);
    final to = side == _Side.lyrics ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _flip.value = to;
    } else {
      _flip.animateTo(to, curve: const Cubic(.77, 0, .175, 1));
    }
  }

  void _toggleLyrics() => _show(_side == _Side.lyrics ? _Side.cover : _Side.lyrics);

  void _menu(MediaItem item) {
    final handler = context.read<AudioPlayerHandler>();
    final l10n = AppLocalizations.of(context)!;
    final artist = (item.artist ?? '').trim();
    final playlistId = item.extras?['playlist_id'] as String? ?? '';
    final shell = SkinShellScope.maybeOf(context);
    showCantoActions(context, title: item.title, actions: [
      cantoAction(Icons.tune_rounded, CantoStrings.playerOptions.of(context), () => showPlayerOptions(context, handler)),
      if (!widget.embedded) cantoAction(Icons.queue_music_rounded, l10n.queueTitle, () => showQueueSheet(context, handler)),
      cantoAction(Icons.playlist_add_rounded, l10n.nowPlayingAddTooltip, () => addCurrentToPlaylist(item)),
      if (artist.isNotEmpty) cantoAction(Icons.person_outline_rounded, CantoStrings.seeArtist.of(context), () => openArtist(artist)),
      if (playlistId.isNotEmpty)
        cantoAction(Icons.shelves, CantoStrings.goToPlaylist.of(context),
            () => shell != null ? shell.openPlaylist(playlistId) : Navigator.of(context).pushNamed('/playlist', arguments: playlistId)),
      if (widget.embedded)
        cantoAction(Icons.picture_in_picture_alt_rounded, l10n.desktopMiniModeEnter, () => DesktopMiniModeService.instance.enter()),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    _seekButtons = context.select<SettingsProvider, bool>((s) => s.showSeekButtons);
    final body = CantoNow(
      builder: (context, item) {
        if (item == null) {
          return Column(
            children: [
              if (!widget.embedded) _bar(look, null),
              Expanded(child: CantoEmpty(title: CantoStrings.nothingPlaying.of(context), body: CantoStrings.nothingPlayingHint.of(context))),
            ],
          );
        }
        return _player(look, item);
      },
    );
    if (widget.embedded) return Material(color: look.wall.wall, child: body);
    return Scaffold(
      backgroundColor: look.wall.wall,
      body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: body))),
    );
  }

  Widget _bar(CantoLook look, MediaItem? item) {
    final album = item?.album ?? '';
    return Padding(
      padding: EdgeInsets.fromLTRB(widget.embedded ? kCantoGutter : 10, 6, 10, 2),
      child: Row(
        children: [
          if (!widget.embedded)
            IconButton(
              tooltip: CantoStrings.close.of(context),
              icon: Icon(Icons.keyboard_arrow_down_rounded, color: look.ink, size: 30),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          Expanded(
            child: Text(album,
                textAlign: widget.embedded ? TextAlign.left : TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: look.ink2, fontSize: 13)),
          ),
          if (item != null)
            IconButton(
              key: const Key('canto_player_menu'),
              tooltip: CantoStrings.options.of(context),
              icon: Icon(Icons.more_vert_rounded, color: look.ink),
              onPressed: () => _menu(item),
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _player(CantoLook look, MediaItem item) {
    final handler = context.read<AudioPlayerHandler>();
    final gutter = widget.embedded ? kCantoGutter : 24.0;
    final poster = look.hand == CantoHand.cartel && _side == _Side.lyrics;
    final titleSize = widget.embedded || poster ? 23.0 : 29.0;
    final title = _Title(
      item: item,
      size: titleSize,
      busy: openingArtist,
      onArtist: (item.artist ?? '').trim().isEmpty ? null : () => openArtist(item.artist!),
    );
    final sides = widget.embedded
        ? Row(children: [
            for (final (side, label) in [(_Side.cover, CantoStrings.cover), (_Side.lyrics, CantoStrings.lyrics), (_Side.queue, CantoStrings.queue)])
              Padding(padding: const EdgeInsets.only(right: 6), child: _sideLink(side, label.of(context), () => _show(side))),
          ])
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _bar(look, item),
        if (poster) Padding(padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 6), child: title),
        Expanded(
          child: _side == _Side.queue
              ? QueueBottomSheet(key: const ValueKey('canto-queue'), audioHandler: handler, embedded: true)
              : Padding(
                  padding: EdgeInsets.symmetric(horizontal: gutter - 4),
                  child: LayoutBuilder(builder: (context, box) => _card(look, item, handler, box.biggest, poster)),
                ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(gutter, widget.embedded ? 10 : 16, gutter - 8, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: poster ? const SizedBox(height: 44) : title),
              if (!widget.embedded) ...[
                GuideTarget(
                  GuideTargetId.lyrics,
                  child: _sideLink(_Side.lyrics, (_side == _Side.lyrics ? CantoStrings.cover : CantoStrings.lyrics).of(context), _toggleLyrics, plain: true),
                ),
                CantoLink(CantoStrings.queue.of(context), onTap: () => showQueueSheet(context, handler)),
              ],
            ],
          ),
        ),
        if (sides != null)
          GuideTarget(
            GuideTargetId.lyrics,
            child: Padding(padding: EdgeInsets.only(left: gutter - 8), child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: sides)),
          ),
        SizedBox(height: widget.embedded ? 0 : 10),
        CantoSeek(item: item, handler: handler, gutter: gutter),
        SizedBox(height: widget.embedded ? 0 : 6),
        _controls(look, handler),
        if (widget.embedded) const Padding(padding: EdgeInsets.only(bottom: 6), child: Center(child: DesktopVolumeControl())) else const SizedBox(height: 22),
      ],
    );
  }

  Widget _sideLink(_Side side, String label, VoidCallback onTap, {bool plain = false}) =>
      CantoLink(label, selected: !plain && _side == side, onTap: onTap);

  Widget _card(CantoLook look, MediaItem item, AudioPlayerHandler handler, Size room, bool poster) {
    final square = math.max(0.0, math.min(room.width, room.height));
    return AnimatedBuilder(
      animation: _flip,
      builder: (context, _) {
        final t = _flip.value;
        final front = t < .5;
        final turn = front ? t * math.pi : (t - 1) * math.pi;
        final face = front
            ? GestureDetector(
                key: const Key('canto_sleeve'),
                onTap: _toggleLyrics,
                child: Semantics(
                  button: true,
                  label: CantoStrings.lyrics.of(context),
                  child: SizedBox.square(
                    dimension: square,
                    child: Stack(
                      children: [
                        CantoCover.media(item, size: square, look: look),
                        // El lomo de la funda.
                        Positioned(left: 0, top: 0, bottom: 0, width: 12, child: ColoredBox(color: Colors.black.withValues(alpha: .16))),
                      ],
                    ),
                  ),
                ),
              )
            : Material(
                color: poster ? look.wall.wall : look.paper,
                child: SizedBox(
                  width: room.width,
                  height: room.height,
                  child: CantoLyrics(item: item, handler: handler, size: poster ? 33 : (widget.embedded ? 19 : 23)),
                ),
              );
        return Center(
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0011)
              ..rotateY(turn),
            child: face,
          ),
        );
      },
    );
  }

  Widget _controls(CantoLook look, AudioPlayerHandler handler) {
    final l10n = AppLocalizations.of(context)!;
    final big = widget.embedded ? 60.0 : 76.0;
    Widget button(IconData icon, String label, VoidCallback onTap, double size) =>
        IconButton(tooltip: label, icon: Icon(icon, color: look.ink, size: size), onPressed: onTap, constraints: const BoxConstraints(minWidth: 48, minHeight: 48));
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (_seekButtons) button(Icons.replay_5_rounded, l10n.nowPlayingRewind5, () => handler.seekRelative(const Duration(seconds: -5)), 24),
        button(Icons.skip_previous_rounded, CantoStrings.previous.of(context), handler.skipToPrevious, 36),
        SizedBox(width: _seekButtons ? 10 : 26),
        CantoPlaying(
          builder: (context, playing) => CantoRound(
            size: big,
            icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            label: (playing ? CantoStrings.pause : CantoStrings.play).of(context),
            onTap: () => cantoTogglePlay(context),
          ),
        ),
        SizedBox(width: _seekButtons ? 10 : 26),
        button(Icons.skip_next_rounded, CantoStrings.next.of(context), handler.skipToNext, 36),
        if (_seekButtons) button(Icons.forward_5_rounded, l10n.nowPlayingForward5, () => handler.seekRelative(const Duration(seconds: 5)), 24),
      ],
    );
  }
}

class _Title extends StatelessWidget {
  final MediaItem item;
  final double size;
  final bool busy;
  final VoidCallback? onArtist;
  const _Title({required this.item, required this.size, required this.busy, required this.onArtist});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    // Un título largo baja de cuerpo en vez de comerse la funda.
    final fitted = item.title.length > 38 ? size * .66 : (item.title.length > 20 ? size * .8 : size);
    final artist = item.artist ?? AppLocalizations.of(context)!.commonUnknownArtist;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: CantoLettering.heading(look, fitted)),
        InkWell(
          onTap: onArtist,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text(artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink2, fontSize: 16))),
                if (busy) ...[
                  const SizedBox(width: 8),
                  SizedBox.square(dimension: 12, child: CircularProgressIndicator(strokeWidth: 2, color: look.ink2)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// El tiempo como un lomo tumbado que se va llenando.
class CantoSeek extends StatefulWidget {
  final MediaItem item;
  final AudioPlayerHandler handler;
  final double gutter;
  const CantoSeek({super.key, required this.item, required this.handler, this.gutter = 24});

  @override
  State<CantoSeek> createState() => _CantoSeekState();
}

class _CantoSeekState extends State<CantoSeek> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final total = widget.item.duration ?? Duration.zero;
    final l10n = AppLocalizations.of(context)!;
    final player = widget.handler.player;
    return RepaintBoundary(
      child: StreamBuilder<Duration>(
        stream: player.positionStream,
        initialData: player.position,
        builder: (context, snapshot) {
          final at = snapshot.data ?? Duration.zero;
          final ms = total.inMilliseconds;
          final value = _drag ?? (ms <= 0 ? 0.0 : (at.inMilliseconds / ms).clamp(0.0, 1.0));
          final shown = Duration(milliseconds: (value * ms).round());
          void seekTo(double v) => widget.handler.seek(Duration(milliseconds: (v.clamp(0.0, 1.0) * ms).round()));
          final step = ms <= 0 ? 0.0 : 5000 / ms;
          final clock = cantoClock(shown.inSeconds), end = cantoClock(total.inSeconds);
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: widget.gutter),
            child: Column(
              children: [
                Semantics(
                  slider: true,
                  label: l10n.nowPlayingSeekLabel,
                  value: l10n.nowPlayingSeekValue(clock, end),
                  increasedValue: l10n.nowPlayingSeekValue(cantoClock(math.min(total.inSeconds, shown.inSeconds + 5)), end),
                  decreasedValue: l10n.nowPlayingSeekValue(cantoClock(math.max(0, shown.inSeconds - 5)), end),
                  onIncrease: ms <= 0 ? null : () => seekTo(value + step),
                  onDecrease: ms <= 0 ? null : () => seekTo(value - step),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      double from(double x) => (x / box.maxWidth).clamp(0.0, 1.0);
                      return MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: ms <= 0 ? null : (d) => seekTo(from(d.localPosition.dx)),
                          onHorizontalDragStart: ms <= 0 ? null : (d) => setState(() => _drag = from(d.localPosition.dx)),
                          onHorizontalDragUpdate: ms <= 0 ? null : (d) => setState(() => _drag = from(d.localPosition.dx)),
                          onHorizontalDragCancel: () => setState(() => _drag = null),
                          onHorizontalDragEnd: ms <= 0
                              ? null
                              : (_) {
                                  final v = _drag;
                                  setState(() => _drag = null);
                                  if (v != null) seekTo(v);
                                },
                          child: SizedBox(
                            height: 44,
                            child: Center(
                              child: Container(
                                height: _drag == null ? 12 : 18,
                                color: look.barSoft,
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(widthFactor: value, heightFactor: 1, child: ColoredBox(color: look.pop)),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                ExcludeSemantics(
                  child: Transform.translate(
                    offset: const Offset(0, -8),
                    child: Row(
                      children: [
                        Text(clock, style: TextStyle(color: look.ink2, fontSize: 13)),
                        const Spacer(),
                        Text(end, style: TextStyle(color: look.ink2, fontSize: 13)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
