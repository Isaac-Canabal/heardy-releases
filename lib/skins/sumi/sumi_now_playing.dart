import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../screens/logic/now_playing_mixin.dart';
import '../../screens/now_playing_screen.dart' show LyricsBottomSheet, QueueBottomSheet, SmartAlbumArt;
import '../../services/audio_player_handler.dart';
import '../../services/desktop_mini_mode_service.dart';
import '../../services/explore_logic.dart';
import '../../services/overlap_view.dart';
import '../../services/playback_speed_logic.dart';
import '../../services/stream_queue_logic.dart';
import '../../widgets/desktop_playback_bar.dart' show DesktopVolumeControl;
import '../../widgets/guide_target.dart';
import '../skin_page.dart';
import 'sumi_guides.dart';
import 'sumi_look.dart';
import 'sumi_parts.dart';
import 'sumi_playback.dart';
import 'sumi_print.dart';
import 'sumi_strings.dart';

enum _Side { plate, lyrics, queue }

/// La lámina de lo que suena, con el sol marcando el avance. Sirve de página, de
/// ruta (`embedded: false`) y de panel del escritorio (con [onClose]).
class SumiNowPlaying extends StatefulWidget {
  final bool embedded, active;
  final VoidCallback? onClose;
  const SumiNowPlaying({super.key, this.embedded = false, this.active = true, this.onClose});
  @override
  State<SumiNowPlaying> createState() => _SumiNowPlayingState();
}

class _SumiNowPlayingState extends State<SumiNowPlaying> with NowPlayingMixin {
  late final _clock = SumiClock(context.read<AudioPlayerHandler>())..active = widget.active;
  _Side _side = _Side.plate;

  @override
  void didUpdateWidget(SumiNowPlaying old) {
    super.didUpdateWidget(old);
    _clock.active = widget.active;
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  bool get _panel => widget.onClose != null;

  @override
  Widget build(BuildContext context) {
    final body = SumiNowItem(builder: (context, handler, item) {
      final look = SumiLook.of(context);
      if (item == null) return _nothing(look);
      return ValueListenableBuilder<OverlapView?>(
        valueListenable: handler.overlapView,
        builder: (context, view, _) {
          final shown = displayedMediaItem(item, view);
          final art = sumiArtworkOf(look, shown);
          return TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: look.paper.of(art.earth).field),
            duration: sumiStill(context) ? Duration.zero : const Duration(milliseconds: 420),
            builder: (context, color, child) => SumiPaperBox(color: color!, child: child!),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: sumiInk),
              child: SafeArea(
                bottom: !widget.embedded,
                child: LayoutBuilder(builder: (context, box) {
                  if (!_panel && box.maxWidth >= SumiBook.minWidth) return _open(look, handler, item, shown, art, box);
                  return _page(look, handler, item, shown, art);
                }),
              ),
            ),
          );
        },
      );
    });
    return widget.embedded ? body : Scaffold(backgroundColor: SumiLook.of(context).paper.paper, body: body);
  }

  Widget _nothing(SumiLook look) => SumiPaperBox(
        color: look.paper.of(SumiEarth.arena).field,
        child: SafeArea(
          child: Stack(children: [
            Center(
              child: SingleChildScrollView(
                child: SumiEmpty(
                  title: SumiStrings.nothingTitle.of(context),
                  body: SumiStrings.nothingBody.of(context),
                  ink: sumiInk,
                  action: _panel
                      ? null
                      : SumiButton(SumiStrings.seeLists.of(context), ink: sumiInk, paper: sumiCut, onTap: () {
                          final shell = SkinShellScope.maybeOf(context);
                          shell == null ? Navigator.of(context).maybePop() : shell.selectPage(SkinPage.home);
                        }),
                ),
              ),
            ),
            if (_panel)
              Align(
                alignment: Alignment.topRight,
                child: SumiTool(SumiGlyph.cerrar,
                    label: SumiStrings.closePanel.of(context), color: sumiInk, onTap: widget.onClose),
              ),
          ]),
        ),
      );

  /// Página ancha: la lámina a un lado, la letra o la cola en el papel.
  Widget _open(SumiLook look, AudioPlayerHandler handler, MediaItem item, MediaItem shown, SumiArtwork art, BoxConstraints box) {
    final side = _side == _Side.plate ? _Side.lyrics : _side;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        width: (box.maxWidth * .48).clamp(340.0, 640.0),
        child: _page(look, handler, item, shown, art, wide: true),
      ),
      Expanded(
        child: SumiPaperBox(
          color: look.paper.paper,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(sumiGutter, 14, sumiGutter, 8),
              child: SumiTabs<_Side>(
                items: [
                  (_Side.lyrics, AppLocalizations.of(context)!.nowPlayingLyricsButton),
                  (_Side.queue, AppLocalizations.of(context)!.nowPlayingQueueButton),
                ],
                value: side,
                color: look.paper.text,
                onChanged: (v) => setState(() => _side = v),
              ),
            ),
            Expanded(child: _sheet(side, handler, item, look)),
          ]),
        ),
      ),
    ]);
  }

  Widget _sheet(_Side side, AudioPlayerHandler handler, MediaItem item, SumiLook look) => side == _Side.queue
      ? QueueBottomSheet(audioHandler: handler, embedded: true)
      : LyricsBottomSheet(
          key: ValueKey(item.id),
          mediaItem: item,
          audioHandler: handler,
          dominantColor: look.paper.paper,
          embedded: true,
        );

  Widget _page(SumiLook look, AudioPlayerHandler handler, MediaItem item, MediaItem shown, SumiArtwork art,
      {bool wide = false}) {
    trackCover(item);
    final l10n = AppLocalizations.of(context)!;
    final source = sumiSourceName(context, shown);
    final vertical = look.showsVertical(source);
    final sheet = _panel && _side != _Side.plate;
    return LayoutBuilder(builder: (context, box) {
      final tight = box.maxHeight < 640 || box.maxWidth < 330;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _top(handler, shown, vertical || _panel ? '' : source),
        if (_panel)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
            child: SumiTabs<_Side>(
              items: [
                (_Side.plate, SumiStrings.print.of(context)),
                (_Side.lyrics, l10n.nowPlayingLyricsButton),
                (_Side.queue, l10n.nowPlayingQueueButton),
              ],
              value: _side,
              color: sumiInk,
              onChanged: (v) => setState(() => _side = v),
            ),
          ),
        Expanded(
          child: sheet
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: ColoredBox(color: look.paper.paper, child: _sheet(_side, handler, item, look)),
                  ),
                )
              : GuideTarget(SumiTargets.sun, child: _canvas(look, shown, art, vertical ? source : null)),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(sumiGutter, tight ? 8 : 14, sumiGutter, 0),
          child: Column(children: [
            Semantics(
              header: true,
              child: Text(shown.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: sumiTitle(tight || shown.title.length > 34 ? 23 : 29, sumiInk)),
            ),
            _artist(shown, l10n),
            SumiSeek(item: item, clock: _clock),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, tight ? 2 : 8),
          child: SumiTransport(play: tight ? 60 : 72, gap: tight ? 18 : 30),
        ),
        if (_panel)
          const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 8), child: _Volume())
        else
          Padding(
            padding: EdgeInsets.fromLTRB(14, 0, 14, tight ? 2 : 8),
            child: _actions(handler, item, l10n, wide),
          ),
      ]);
    });
  }

  Widget _top(AudioPlayerHandler handler, MediaItem shown, String source) {
    final id = sumiPlaylistOf(shown);
    final shell = SkinShellScope.maybeOf(context);
    void openList() =>
        shell != null ? shell.openPlaylist(id!) : Navigator.of(context).pushNamed('/playlist', arguments: id);
    return Padding(
      padding: EdgeInsets.fromLTRB(widget.embedded ? 12 : 4, 6, 8, 0),
      child: Row(children: [
        if (!widget.embedded)
          SumiTool(SumiGlyph.atras,
              label: AppLocalizations.of(context)!.commonBack,
              color: sumiInk,
              onTap: () => Navigator.of(context).maybePop()),
        Expanded(
          child: source.isEmpty
              ? const SizedBox(height: 48)
              : Align(
                  alignment: Alignment.centerLeft,
                  child: SumiTap(
                    sink: false,
                    onTap: id == null ? null : openList,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(source,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: sumiTitle(18, sumiInk, height: 1.3)),
                    ),
                  ),
                ),
        ),
        if (shell?.isDesktop ?? false)
          Tooltip(
            message: AppLocalizations.of(context)!.desktopMiniModeEnter,
            child: SumiTap(
              onTap: () => DesktopMiniModeService.instance.enter(),
              child: const SizedBox.square(
                  dimension: 48, child: Icon(Icons.picture_in_picture_alt_outlined, size: 21, color: sumiInk)),
            ),
          ),
        if (_panel) AddCurrentTool(onAdd: () => addCurrentToPlaylist(shown), item: shown),
        _options(handler),
        if (_panel)
          SumiTool(SumiGlyph.cerrar,
              label: SumiStrings.closePanel.of(context), color: sumiInk, size: 20, onTap: widget.onClose),
      ]),
    );
  }

  /// El punto avisa de que hay algo fuera de lo normal encendido.
  Widget _options(AudioPlayerHandler handler) => StreamBuilder<PlaybackState>(
        stream: handler.playbackState,
        initialData: handler.playbackState.value,
        builder: (context, state) => StreamBuilder<Duration?>(
          stream: handler.sleepTimerStream,
          initialData: handler.sleepTimerRemainingNow,
          builder: (context, sleep) {
            final s = state.data!;
            final on = s.shuffleMode == AudioServiceShuffleMode.all ||
                s.repeatMode != AudioServiceRepeatMode.none ||
                sleep.data != null ||
                handler.sleepTracksRemaining.value != null ||
                !isDefaultPlayback(handler.player.speed, handler.player.pitch);
            return SumiTool(SumiGlyph.mas,
                key: const Key('sumi_player_options'),
                label: SumiStrings.playerOptions.of(context),
                color: sumiInk,
                dot: on ? SumiLook.of(context).paper.seal : null,
                onTap: () => showPlayerOptions(context, handler));
          },
        ),
      );

  Widget _canvas(SumiLook look, MediaItem shown, SumiArtwork art, String? vertical) {
    final artPath = shown.extras?['artPath'] as String? ?? '';
    final artUrl = remoteArtUrlFor(artPath, shown.artUri);
    final cover = look.playerCover && (artPath.isNotEmpty || artUrl != null);
    const inset = EdgeInsets.fromLTRB(8, 4, 8, 0);
    return LayoutBuilder(builder: (context, box) {
      final frame = sumiPrintRect(box.biggest, inset: inset);
      final unit = frame.width / 400;
      return Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            key: const Key('sumi_sun'),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onHorizontalDragUpdate: (d) => _clock.drag = ((d.localPosition.dx - frame.left) / unit - 48) / 304,
            onHorizontalDragEnd: (_) => _clock.drop(shown),
            onHorizontalDragCancel: () => _clock.drag = null,
          ),
        ),
        Positioned.fill(
          child: SumiPrint(
            print: cover ? 'mesa' : art.motif.name,
            earth: art.earth,
            look: look,
            inset: inset,
            tick: _clock,
            progress: () => _clock.progress(shown),
          ),
        ),
        if (cover)
          Positioned(
            left: frame.left + 44 * unit,
            top: frame.top + (367 - 232) * unit,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(border: Border.all(color: sumiInk, width: 5)),
                position: DecorationPosition.foreground,
                child: SmartAlbumArt(artPath: artPath, artUrl: artUrl, title: shown.title, size: 232 * unit),
              ),
            ),
          ),
        if (vertical != null)
          Positioned(
            left: 22,
            top: 12,
            child: GestureDetector(
              onTap: () {
                final id = sumiPlaylistOf(shown);
                if (id == null) return;
                final shell = SkinShellScope.maybeOf(context);
                shell != null ? shell.openPlaylist(id) : Navigator.of(context).pushNamed('/playlist', arguments: id);
              },
              child: SumiVertical(vertical, size: 20, maxHeight: box.maxHeight * .5),
            ),
          ),
      ]);
    });
  }

  Widget _artist(MediaItem shown, AppLocalizations l10n) {
    final artist = (shown.artist ?? '').trim();
    return SumiTap(
      sink: false,
      onTap: artist.isEmpty ? null : () => openArtist(artist),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        alignment: Alignment.center,
        child: openingArtist
            ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: sumiInk))
            : Text(artist.isEmpty ? l10n.commonUnknownArtist : artist,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: sumiText(18, sumiInk)),
      ),
    );
  }

  Widget _actions(AudioPlayerHandler handler, MediaItem item, AppLocalizations l10n, bool wide) {
    Widget action(SumiGlyph glyph, String label, VoidCallback onTap, {Key? key}) => SumiTap(
          key: key,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              SumiIcon(glyph, size: 19, color: sumiInk),
              const SizedBox(width: 8),
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sumiText(16, sumiInk, weight: FontWeight.w700)),
              ),
            ]),
          ),
        );
    final look = SumiLook.of(context);
    return GuideTarget(
      SumiTargets.playerActions,
      child: Row(children: [
        if (!wide)
          Expanded(
            child: GuideTarget(
              GuideTargetId.lyrics,
              child: action(SumiGlyph.letra, l10n.nowPlayingLyricsButton,
                  () => showLyricsSheet(context, handler, item, look.paper.paper),
                  key: const Key('sumi_lyrics')),
            ),
          ),
        if (!wide)
          Expanded(
            child: action(SumiGlyph.cola, l10n.nowPlayingQueueButton, () => showQueueSheet(context, handler),
                key: const Key('sumi_queue')),
          ),
        if (nowPlayingAddAction(item) != NowPlayingAddAction.none)
          Expanded(
            child: action(SumiGlyph.anadir, l10n.nowPlayingAddButton, () => addCurrentToPlaylist(item),
                key: const Key('sumi_add_current')),
          ),
        if (wide) const Expanded(child: _Volume()),
      ]),
    );
  }
}

class AddCurrentTool extends StatelessWidget {
  final MediaItem item;
  final VoidCallback onAdd;
  const AddCurrentTool({super.key, required this.item, required this.onAdd});

  @override
  Widget build(BuildContext context) => nowPlayingAddAction(item) == NowPlayingAddAction.none
      ? const SizedBox.shrink()
      : SumiTool(SumiGlyph.anadir,
          label: AppLocalizations.of(context)!.nowPlayingAddButton, color: sumiInk, onTap: onAdd);
}

/// El volumen compartido hereda los colores del papel; aquí va sobre un campo.
class _Volume extends StatelessWidget {
  const _Volume();
  @override
  Widget build(BuildContext context) => Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: SumiLook.of(context).paper.paper,
            borderRadius: BorderRadius.circular(24),
          ),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: FittedBox(fit: BoxFit.scaleDown, child: DesktopVolumeControl()),
          ),
        ),
      );
}
