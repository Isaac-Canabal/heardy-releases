import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../screens/logic/now_playing_mixin.dart';
import '../../screens/now_playing_screen.dart' show LyricsBottomSheet, QueueBottomSheet;
import '../../services/audio_player_handler.dart';
import '../../services/desktop_mini_mode_service.dart';
import '../../services/desktop_title_bar.dart';
import '../../services/explore_logic.dart';
import '../../services/stream_queue_logic.dart';
import '../../widgets/desktop_playback_bar.dart' show DesktopVolumeControl;
import '../../widgets/guide_target.dart';
import '../skin_page.dart';
import 'gota_character.dart';
import 'gota_guides.dart';
import 'gota_icons.dart';
import 'gota_palette.dart';
import 'gota_player.dart';
import 'gota_strings.dart';
import 'gota_tide.dart';
import 'gota_widgets.dart';

/// Dónde cae cada cosa en la columna de tinta para un alto dado. Pura para
/// poder comprobar que la superficie nunca llega a la navegación.
class GotaColumnLayout {
  const GotaColumnLayout._(this.row, this.nav, this.song, this.top, this.bottom, this.character, this.seekBar);

  /// Alto de cada sección, y dónde acaba la última.
  final double row;
  final double nav;

  /// Alto del bloque sumergido.
  final double song;

  /// Superficie al final y al principio de la canción.
  final double top;
  final double bottom;
  final double character;
  final bool seekBar;

  static const width = 236.0;
  static const sections = 6;

  factory GotaColumnLayout(double height, {required double textScale, required bool panelOpen}) {
    final row = (height >= 700 ? 48.0 : 44.0);
    final nav = 14 + row * sections;
    // Con el panel abierto la barra ya está allí.
    final seekBar = !panelOpen && height >= 740;
    final song = 78 + 42 * textScale + (seekBar ? 48 + 19 * textScale : 0);
    final bottom = height - song;
    final room = bottom - nav;
    // Gota encoge en ventanas bajas para dejarle recorrido a la tinta.
    final character = (room * .62).clamp(64.0, 128.0);
    final top = math.min(nav + 12 + GotaCharacter.heightFor(GotaPose.float, character), bottom - 24);
    return GotaColumnLayout._(row, nav, song, top, bottom, character, seekBar);
  }
}

/// Escritorio: a la izquierda, la columna que se llena de tinta con la canción;
/// en medio, el contenido; a la derecha, lo que suena con su letra y su cola.
class GotaDesktopShell extends StatelessWidget {
  final SkinShell shell;
  final Widget content;
  const GotaDesktopShell({super.key, required this.shell, required this.content});

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    return Material(
      color: tones.paper,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: GotaColumnLayout.width,
            child: FocusTraversalGroup(child: _InkColumn(shell: shell)),
          ),
          VerticalDivider(width: 1.8, thickness: 1.8, color: tones.line),
          Expanded(child: FocusTraversalGroup(child: ClipRect(child: content))),
          if (shell.panelOpen) ...[
            VerticalDivider(width: 1.8, thickness: 1.8, color: tones.line),
            SizedBox(
              width: MediaQuery.sizeOf(context).width >= 1240 ? 340 : 304,
              child: FocusTraversalGroup(child: const _NowPanel()),
            ),
          ],
        ],
      ),
    );
  }
}

class _InkColumn extends StatefulWidget {
  const _InkColumn({required this.shell});
  final SkinShell shell;

  @override
  State<_InkColumn> createState() => _InkColumnState();
}

class _InkColumnState extends State<_InkColumn> with SingleTickerProviderStateMixin, GotaTideState {
  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    final shell = widget.shell;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return LayoutBuilder(builder: (context, box) {
      final height = box.maxHeight;
      final at = GotaColumnLayout(height, textScale: scale, panelOpen: shell.panelOpen);
      Widget item(SkinPage page, GotaIcons icon, String label) =>
          SizedBox(height: at.row, child: _Section(shell: shell, page: page, icon: icon, label: label));
      return Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: ClipPath(
                clipper: GotaWetClipper(tide, bottom: at.bottom, top: at.top),
                child: ColoredBox(color: tones.ink),
              ),
            ),
          ),
          Positioned.fill(
            child: GuideTarget(
              GotaGuideTargets.tide,
              child: GotaFloatZone(
                tide: tide,
                bottom: at.bottom,
                top: at.top,
                inkWidth: GotaColumnLayout.width,
                center: GotaColumnLayout.width / 2,
                zoneLeft: 0,
                characterWidth: at.character,
                zoneTop: at.nav + 4,
                zoneBottom: at.song,
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            top: 10,
            child: GuideTarget(
              GuideTargetId.navigation,
              child: Column(
                children: [
                  item(SkinPage.home, GotaIcons.home, GotaStrings.home.of(context)),
                  item(SkinPage.add, GotaIcons.add, GotaStrings.add.of(context)),
                  item(SkinPage.explore, GotaIcons.compass, l10n.exploreTitle),
                  item(SkinPage.statistics, GotaIcons.bars, l10n.statsScreenTitle),
                  item(SkinPage.inbox, GotaIcons.inbox, GotaStrings.inbox.of(context)),
                  item(SkinPage.settings, GotaIcons.settings, l10n.settingsTitle),
                ],
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 0,
            height: at.song,
            child: _Submerged(tide: tide, shell: shell, seekBar: at.seekBar),
          ),
        ],
      );
    });
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.shell, required this.page, required this.icon, required this.label});
  final SkinShell shell;
  final SkinPage page;
  final GotaIcons icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final current = shell.page == page;
    final badge = page == SkinPage.home ? 0 : shell.badgeOf(page);
    final color = current ? Colors.white : tones.text;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: GotaTap(
        key: Key('gota_nav_${page.name}'),
        onTap: () => shell.selectPage(page),
        selected: current,
        sink: false,
        radius: 24,
        label: badge > 0 ? '$label, $badge' : label,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: ShapeDecoration(color: current ? tones.ink : null, shape: const StadiumBorder()),
          child: Row(
            children: [
              GotaIcon(icon, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: current ? GotaType.heading(16, color) : GotaType.strong(16, color)),
              ),
              if (badge > 0) Text('$badge', style: GotaType.strong(15, color)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bajo la superficie: qué suena y los controles de siempre.
class _Submerged extends StatelessWidget {
  const _Submerged({required this.tide, required this.shell, required this.seekBar});
  final GotaTide tide;
  final SkinShell shell;
  final bool seekBar;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final handler = context.read<AudioPlayerHandler>();
    final panel = GotaRound(GotaIcons.panel,
        key: const Key('gota_panel_toggle'),
        outline: false,
        color: Colors.white,
        label: GotaStrings.nowPanel.of(context),
        onTap: () => shell.setPanelOpen(!shell.panelOpen));
    return GotaNowPlaying(builder: (context, item) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 6),
          GotaTap(
            onTap: item == null ? null : () => shell.setPanelOpen(true),
            radius: 12,
            sink: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item?.title ?? GotaStrings.nothingPlaying.of(context),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: GotaType.heading(17, Colors.white)),
                  Text(item?.artist ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GotaType.text(14, Colors.white.withValues(alpha: .88))),
                ],
              ),
            ),
          ),
          if (seekBar) GotaSeekBar(tide: tide, color: Colors.white, thumb: tones.accent),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GotaRound(GotaIcons.previous,
                  outline: false,
                  color: Colors.white,
                  label: GotaStrings.previous.of(context),
                  onTap: item == null ? null : handler.skipToPrevious),
              const GotaPlayButton(size: 52),
              GotaRound(GotaIcons.next,
                  outline: false,
                  color: Colors.white,
                  label: GotaStrings.next.of(context),
                  onTap: item == null ? null : handler.skipToNext),
              panel,
            ],
          ),
          const SizedBox(height: 12),
        ],
      );
    });
  }
}

class _NowPanel extends StatefulWidget {
  const _NowPanel();

  @override
  State<_NowPanel> createState() => _NowPanelState();
}

class _NowPanelState extends State<_NowPanel>
    with SingleTickerProviderStateMixin, GotaTideState, NowPlayingMixin {
  bool _queue = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tones = GotaTones.of(context);
    final handler = context.read<AudioPlayerHandler>();
    return GotaNowPlaying(builder: (context, item) {
      if (item == null) {
        return Center(child: SingleChildScrollView(child: GotaEmpty(title: l10n.nowPlayingNoMusic)));
      }
      trackCover(item);
      return LayoutBuilder(builder: (context, box) {
        final tall = box.maxHeight >= 740;
        return Column(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * .72),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Column(
                  children: [
                    _about(context, item, tones, tall),
                    const SizedBox(height: 10),
                    GuideTarget(
                      GotaGuideTargets.precise,
                      child: GotaSeekBar(tide: tide, color: tones.text, thumb: tones.mark),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GotaShuffleButton(
                            color: tones.isNight ? Colors.white : tones.ink,
                            onColor: tones.isNight ? tones.ink : Colors.white),
                        GotaRound(GotaIcons.previous,
                            outline: false,
                            iconSize: 28,
                            label: GotaStrings.previous.of(context),
                            onTap: handler.skipToPrevious),
                        const GotaPlayButton(size: 60),
                        GotaRound(GotaIcons.next,
                            outline: false,
                            iconSize: 28,
                            label: GotaStrings.next.of(context),
                            onTap: handler.skipToNext),
                        GotaRound(GotaIcons.dots,
                            key: const Key('gota_player_options'),
                            outline: false,
                            label: GotaStrings.more.of(context),
                            onTap: () => showGotaPlayerOptions(context, handler)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: DesktopVolumeControl(),
                          ),
                        ),
                        if (nowPlayingAddAction(item) != NowPlayingAddAction.none)
                          GotaRound(GotaIcons.playlistAdd,
                              outline: false,
                              label: l10n.nowPlayingAddTooltip,
                              onTap: () => addCurrentToPlaylist(item)),
                        GotaRound(GotaIcons.mini,
                            outline: false,
                            label: l10n.desktopMiniModeEnter,
                            onTap: DesktopMiniModeService.instance.enter),
                      ],
                    ),
                    const SizedBox(height: 6),
                    GotaSegments<bool>(
                      options: {false: l10n.nowPlayingLyricsButton, true: l10n.nowPlayingQueueButton},
                      value: _queue,
                      keyOf: (q) => Key(q ? 'gota_tab_queue' : 'gota_tab_lyrics'),
                      onChanged: (q) => setState(() => _queue = q),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: GuideTarget(
                GuideTargetId.lyrics,
                child: _queue
                    ? QueueBottomSheet(audioHandler: handler, embedded: true)
                    : LyricsBottomSheet(
                        mediaItem: item,
                        audioHandler: handler,
                        dominantColor: dominantColor,
                        embedded: true,
                        onToggleExpanded: () => Navigator.of(context, rootNavigator: true)
                            .push(MaterialPageRoute<void>(builder: (_) => const _LyricsPage())),
                      ),
              ),
            ),
          ],
        );
      });
    });
  }

  /// Portada, título y artista: apilados si hay alto, en fila si no.
  Widget _about(BuildContext context, MediaItem item, GotaTones tones, bool tall) {
    final cover = GotaCover(
      seed: item.id,
      artPath: item.gotaArt,
      artUrl: remoteArtUrlFor(item.gotaArt, item.artUri),
      size: tall ? 200 : 76,
    );
    final artist = item.artist ?? '';
    final text = Column(
      crossAxisAlignment: tall ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: tall ? TextAlign.center : null,
            style: GotaType.title(tall ? 25 : 20, tones.text)),
        if (artist.isNotEmpty)
          GotaTap(
            onTap: openingArtist ? null : () => openArtist(artist),
            radius: 10,
            sink: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Text(artist,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: GotaType.text(16, tones.muted)),
            ),
          ),
      ],
    );
    return tall
        ? Column(children: [cover, const SizedBox(height: 14), text])
        : Row(children: [cover, const SizedBox(width: 14), Expanded(child: text)]);
  }
}

/// La letra a toda la ventana, con la portada sobre tinta al lado. El modo cine
/// deja sólo la letra.
class _LyricsPage extends StatefulWidget {
  const _LyricsPage();

  @override
  State<_LyricsPage> createState() => _LyricsPageState();
}

class _LyricsPageState extends State<_LyricsPage>
    with SingleTickerProviderStateMixin, GotaTideState, NowPlayingMixin {
  bool _cinema = false;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final handler = context.read<AudioPlayerHandler>();
    void close() => Navigator.of(context).maybePop();
    return Scaffold(
      backgroundColor: tones.paper,
      body: GotaNowPlaying(builder: (context, item) {
        if (item == null) {
          return Center(
              child: GotaPill(GotaStrings.close.of(context), icon: GotaIcons.close, accent: true, onTap: close));
        }
        trackCover(item);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_cinema)
              Container(
                width: 340,
                color: tones.ink,
                padding: const EdgeInsets.fromLTRB(28, 20, 28, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GotaRound(GotaIcons.back,
                        key: const Key('gota_lyrics_back'),
                        color: Colors.white,
                        label: GotaStrings.back.of(context),
                        onTap: close),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GotaCover(
                                seed: item.id,
                                artPath: item.gotaArt,
                                artUrl: remoteArtUrlFor(item.gotaArt, item.artUri),
                                size: 220,
                                wet: true,
                              ),
                              const SizedBox(height: 22),
                              Text(item.title,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: GotaType.title(28, Colors.white)),
                              const SizedBox(height: 8),
                              Text(item.artist ?? '',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GotaType.text(17, Colors.white.withValues(alpha: .88))),
                            ],
                          ),
                        ),
                      ),
                    ),
                    GotaSeekBar(tide: tide, color: Colors.white, thumb: tones.accent),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        GotaRound(GotaIcons.previous,
                            outline: false,
                            color: Colors.white,
                            label: GotaStrings.previous.of(context),
                            onTap: handler.skipToPrevious),
                        const GotaPlayButton(size: 60),
                        GotaRound(GotaIcons.next,
                            outline: false,
                            color: Colors.white,
                            label: GotaStrings.next.of(context),
                            onTap: handler.skipToNext),
                      ],
                    ),
                  ],
                ),
              ),
            Expanded(
              child: LyricsBottomSheet(
                mediaItem: item,
                audioHandler: handler,
                dominantColor: dominantColor,
                embedded: true,
                expanded: true,
                onToggleExpanded: close,
                cinemaMode: _cinema,
                onToggleCinemaMode: () => setState(() => _cinema = !_cinema),
              ),
            ),
          ],
        );
      }),
    );
  }
}

/// La barra de título: papel, la gota y los botones de Windows. Vive fuera del
/// `Navigator`, así que no usa nada que necesite un `Overlay`.
class GotaTitleBar extends StatefulWidget {
  const GotaTitleBar({super.key});

  @override
  State<GotaTitleBar> createState() => _GotaTitleBarState();
}

class _GotaTitleBarState extends State<GotaTitleBar> with WindowListener {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.isMaximized().then((value) {
      if (mounted && value != _maximized) setState(() => _maximized = value);
    });
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() => setState(() => _maximized = true);

  @override
  void onWindowUnmaximize() => setState(() => _maximized = false);

  void _run(WindowCaptionAction action) => switch (action) {
        WindowCaptionAction.minimize => windowManager.minimize(),
        WindowCaptionAction.maximize => windowManager.maximize(),
        WindowCaptionAction.restore => windowManager.unmaximize(),
        WindowCaptionAction.close => windowManager.close(),
      };

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final spec = desktopTitleBarFor(maximized: _maximized);
    final bar = Material(
      color: tones.paper,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tones.line, width: 1.8))),
        child: SizedBox(
          height: spec.height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onPanStart: (_) => windowManager.startDragging(),
                  onDoubleTap: () => _run(titleBarDoubleClickAction(maximized: _maximized)),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 24),
                    child: Row(
                      children: [
                        GotaIcon(GotaIcons.drop, color: tones.mark, size: 18),
                        const SizedBox(width: 10),
                        Text('Heardy',
                            textScaler: TextScaler.noScaling, style: GotaType.heading(15, tones.text)),
                      ],
                    ),
                  ),
                ),
              ),
              for (final action in spec.buttons)
                _Caption(action: action, color: tones.text, onTap: () => _run(action)),
            ],
          ),
        ),
      ),
    );
    if (spec.resizeEdge == 0) return bar;
    // `DragToResizeArea` lleva un `Expanded` dentro: necesita alto acotado.
    return SizedBox(
      height: spec.height,
      child: DragToResizeArea(
        resizeEdgeSize: spec.resizeEdge,
        enableResizeEdges: const [ResizeEdge.topLeft, ResizeEdge.top, ResizeEdge.topRight],
        child: bar,
      ),
    );
  }
}

class _Caption extends StatefulWidget {
  const _Caption({required this.action, required this.color, required this.onTap});
  final WindowCaptionAction action;
  final Color color;
  final VoidCallback onTap;

  @override
  State<_Caption> createState() => _CaptionState();
}

class _CaptionState extends State<_Caption> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final close = widget.action == WindowCaptionAction.close;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Semantics(
        button: true,
        label: switch (widget.action) {
          WindowCaptionAction.minimize => GotaStrings.windowMinimize,
          WindowCaptionAction.maximize => GotaStrings.windowMaximize,
          WindowCaptionAction.restore => GotaStrings.windowRestore,
          WindowCaptionAction.close => GotaStrings.close,
        }
            .of(context),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: ColoredBox(
            color: !_hovered
                ? Colors.transparent
                : close
                    ? const Color(0xFFC42B1C)
                    : widget.color.withValues(alpha: .12),
            child: SizedBox(
              width: windowCaptionButtonWidth,
              child: Center(
                child: CustomPaint(
                  size: const Size.square(10),
                  painter: _GlyphPainter(widget.action, _hovered && close ? Colors.white : widget.color),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Los símbolos de Windows con el trazo redondo de Gota.
class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.action, this.color);
  final WindowCaptionAction action;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final box = Offset.zero & size;
    switch (action) {
      case WindowCaptionAction.minimize:
        canvas.drawLine(box.centerLeft, box.centerRight, paint);
      case WindowCaptionAction.maximize:
        canvas.drawRRect(RRect.fromRectAndRadius(box.deflate(.5), const Radius.circular(3)), paint);
      case WindowCaptionAction.restore:
        canvas.drawRRect(
            RRect.fromRectAndRadius(const Rect.fromLTRB(.5, 2.5, 7.5, 9.5), const Radius.circular(2)), paint);
        canvas.drawPath(
            Path()
              ..moveTo(3.5, .5)
              ..lineTo(7.5, .5)
              ..quadraticBezierTo(9.5, .5, 9.5, 2.5)
              ..lineTo(9.5, 6.5),
            paint);
      case WindowCaptionAction.close:
        canvas
          ..drawLine(box.topLeft, box.bottomRight, paint)
          ..drawLine(box.topRight, box.bottomLeft, paint);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.action != action || old.color != color;
}
