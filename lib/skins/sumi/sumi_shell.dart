import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../screens/now_playing_route.dart';
import '../../screens/settings_screen.dart';
import '../../services/audio_player_handler.dart';
import '../../services/desktop_title_bar.dart' show desktopTitleBarFor;
import '../../theme/nav_tabs.dart';
import '../../widgets/guide_target.dart';
import '../skin_page.dart';
import 'sumi_look.dart';
import 'sumi_now_playing.dart';
import 'sumi_parts.dart';
import 'sumi_playback.dart';
import 'sumi_print.dart';
import 'sumi_strings.dart';

String sumiPageLabel(BuildContext context, SkinPage page) => switch (page) {
      SkinPage.home => SumiStrings.navHome.of(context),
      SkinPage.nowPlaying => SumiStrings.navPlaying.of(context),
      SkinPage.statistics => SumiStrings.navTime.of(context),
      SkinPage.library => SumiStrings.yourLists.of(context),
      SkinPage.explore => AppLocalizations.of(context)!.exploreTitle,
      _ => navTabDef(page.tab!).label(AppLocalizations.of(context)!),
    };

SumiGlyph _glyphOf(SkinPage page) => switch (page) {
      SkinPage.home || SkinPage.library => SumiGlyph.inicio,
      SkinPage.nowPlaying => SumiGlyph.suena,
      SkinPage.add => SumiGlyph.anadir,
      SkinPage.statistics => SumiGlyph.tiempo,
      SkinPage.explore => SumiGlyph.explorar,
      SkinPage.inbox => SumiGlyph.bandeja,
      SkinPage.settings => SumiGlyph.ajustes,
    };

class SumiMobileShell extends StatelessWidget {
  final SkinShell shell;
  final Widget content;
  const SumiMobileShell({super.key, required this.shell, required this.content});

  @override
  Widget build(BuildContext context) => SumiNowItem(builder: (context, _, item) {
        final look = SumiLook.of(context);
        final playing = shell.page == SkinPage.nowPlaying;
        final field = playing ? look.paper.of(item == null ? SumiEarth.arena : sumiArtworkOf(look, item).earth).field : null;
        // Las páginas con lámina llegan hasta arriba del todo: van siempre sobre
        // un campo de tierra, donde los iconos del sistema son oscuros.
        final onField = switch (shell.page) {
          SkinPage.home || SkinPage.nowPlaying || SkinPage.add || SkinPage.statistics => true,
          _ => false,
        };
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (onField || !look.paper.isDark ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light).copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: field ?? look.paper.paper,
            systemNavigationBarIconBrightness:
                field == null && look.paper.isDark ? Brightness.light : Brightness.dark,
          ),
          child: Scaffold(
            backgroundColor: field ?? look.paper.paper,
            body: Column(children: [
              Expanded(child: SumiPaperBox(color: look.paper.paper, child: content)),
              if (!playing && shell.page != SkinPage.home) const SumiMiniPlayer(),
              _NavBar(shell: shell, field: field),
            ]),
          ),
        );
      });
}

class _NavBar extends StatelessWidget {
  final SkinShell shell;
  final Color? field;
  const _NavBar({required this.shell, required this.field});

  @override
  Widget build(BuildContext context) {
    final paper = SumiLook.of(context).paper;
    final on = field == null ? paper.text : sumiInk, off = field == null ? paper.text2 : sumiInk;
    return SumiPaperBox(
      color: field ?? paper.paper,
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
              child: GuideTarget(
                GuideTargetId.navigation,
                child: Row(children: [
                  for (final page in const [
                    SkinPage.home,
                    SkinPage.nowPlaying,
                    SkinPage.add,
                    SkinPage.statistics,
                  ])
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: shell.page == page,
                        child: SumiTap(
                          key: Key('sumi_nav_${page.name}'),
                          onTap: () => shell.selectPage(page),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 54),
                            alignment: Alignment.center,
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Stack(clipBehavior: Clip.none, children: [
                                SumiIcon(_glyphOf(page), size: 22, color: shell.page == page ? on : off),
                                if (shell.badgeOf(page) > 0)
                                  Positioned(right: -7, top: -3, child: SumiDot(color: paper.seal)),
                              ]),
                              const SizedBox(height: 3),
                              Text(
                                sumiPageLabel(context, page),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                                style: sumiText(13.5, shell.page == page ? on : off,
                                    weight: shell.page == page ? FontWeight.w700 : FontWeight.w500),
                              ),
                            ]),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Franja de lo que suena para las páginas que no son Inicio ni Suena.
class SumiMiniPlayer extends StatelessWidget {
  const SumiMiniPlayer({super.key});

  @override
  Widget build(BuildContext context) => SumiNowItem(builder: (context, handler, item) {
        if (item == null) return const SizedBox.shrink();
        final look = SumiLook.of(context), paper = look.paper;
        final shell = SkinShellScope.maybeOf(context);
        void open() =>
            shell != null ? shell.openNowPlaying() : Navigator.of(context, rootNavigator: true).push(nowPlayingRoute());
        return ColoredBox(
          color: paper.paper,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _Progress(item: item, handler: handler),
            Semantics(
              button: true,
              label: SumiStrings.openPlayer.of(context),
              child: SumiTap(
                sink: false,
                onTap: open,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 7, 12, 7),
                  child: Row(children: [
                    SizedBox.square(
                      dimension: 44,
                      child: SumiPictogram(artwork: sumiArtworkOf(look, item), paper: paper, radius: 8, fill: .84),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: sumiText(17, paper.text, weight: FontWeight.w700, height: 1.2)),
                            Text(item.artist ?? AppLocalizations.of(context)!.commonUnknownArtist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: sumiText(15, paper.text2, height: 1.2)),
                          ]),
                    ),
                    const SizedBox(width: 8),
                    SumiPlayButton(size: 46, color: paper.text, onColor: paper.paper),
                  ]),
                ),
              ),
            ),
          ]),
        );
      });
}

class _Progress extends StatefulWidget {
  final MediaItem item;
  final AudioPlayerHandler handler;
  const _Progress({required this.item, required this.handler});
  @override
  State<_Progress> createState() => _ProgressState();
}

class _ProgressState extends State<_Progress> {
  late final _clock = SumiClock(widget.handler)..active = true;

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paper = SumiLook.of(context).paper;
    return RepaintBoundary(
      child: SizedBox(
        height: 2,
        width: double.infinity,
        child: CustomPaint(
            painter: _ProgressPainter(_clock, () => _clock.progress(widget.item), paper.text, paper.line)),
      ),
    );
  }
}

class _ProgressPainter extends CustomPainter {
  final double Function() progress;
  final Color ink, rest;
  _ProgressPainter(Listenable clock, this.progress, this.ink, this.rest) : super(repaint: clock);
  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = rest)
      ..drawRect(Rect.fromLTWH(0, 0, size.width * progress(), size.height), Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_ProgressPainter old) => old.ink != ink || old.rest != rest;
}

/// Escritorio: lomo de tinta, el libro abierto y, al lado, lo que suena.
class SumiDesktopShell extends StatelessWidget {
  final SkinShell shell;
  final Widget content;
  const SumiDesktopShell({super.key, required this.shell, required this.content});

  @override
  Widget build(BuildContext context) {
    final paper = SumiLook.of(context).paper;
    final width = MediaQuery.sizeOf(context).width;
    // Con «Suena» abierto a toda página, el panel sobraría.
    final panel = shell.panelOpen && shell.page != SkinPage.nowPlaying;
    return Scaffold(
      backgroundColor: paper.paper,
      body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(width: 96, child: _Spine(shell: shell)),
        Expanded(
          child: Column(children: [
            Expanded(child: SumiPaperBox(color: paper.paper, child: content)),
            if (!panel && shell.page != SkinPage.nowPlaying) SumiDesktopBar(shell: shell),
          ]),
        ),
        if (panel) const SizedBox(width: 2, child: ColoredBox(color: sumiInk)),
        if (panel)
          SizedBox(
            width: width < 1200 ? 316 : 360,
            child: SumiNowPlaying(embedded: true, onClose: () => shell.setPanelOpen(false)),
          ),
      ]),
    );
  }
}

class _Spine extends StatelessWidget {
  final SkinShell shell;
  const _Spine({required this.shell});

  @override
  Widget build(BuildContext context) {
    final paper = SumiLook.of(context).paper;
    final ground = paper.isDark ? paper.background : sumiInk;
    Widget item(SkinPage page) {
      final on = shell.page == page;
      final color = on ? sumiCut : sumiCut.withValues(alpha: .74);
      return Semantics(
        button: true,
        selected: on,
        child: SumiTap(
          key: Key('sumi_nav_${page.name}'),
          onTap: () => shell.selectPage(page),
          child: Container(
            width: 84,
            constraints: const BoxConstraints(minHeight: 56),
            alignment: Alignment.center,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(clipBehavior: Clip.none, children: [
                SumiIcon(_glyphOf(page), size: 22, color: color),
                if (on) const Positioned(left: -18, top: 7, child: SumiDot(color: Color(0xFFE0745A), size: 7)),
                if (shell.badgeOf(page) > 0)
                  Positioned(
                    right: -22,
                    top: -5,
                    child: Text(
                      shell.badgeOf(page) > 99 ? '99+' : '${shell.badgeOf(page)}',
                      textScaler: TextScaler.noScaling,
                      style: sumiText(12.5, const Color(0xFFF0A48F), weight: FontWeight.w700),
                    ),
                  ),
              ]),
              const SizedBox(height: 4),
              Text(
                sumiPageLabel(context, page),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                style: sumiText(14, color, weight: on ? FontWeight.w700 : FontWeight.w500),
              ),
            ]),
          ),
        ),
      );
    }

    return ColoredBox(
      color: ground,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: sumiCut),
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Column(children: [
                    const SumiSeal(size: 38, color: Color(0xFFB73E2B)),
                    const SizedBox(height: 18),
                    GuideTarget(
                      GuideTargetId.navigation,
                      child: Column(children: [
                        for (final page in const [
                          SkinPage.home,
                          SkinPage.nowPlaying,
                          SkinPage.explore,
                          SkinPage.add,
                          SkinPage.inbox,
                          SkinPage.statistics,
                        ])
                          item(page),
                      ]),
                    ),
                  ]),
                  item(SkinPage.settings),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Franja inferior del escritorio con el panel cerrado.
class SumiDesktopBar extends StatefulWidget {
  final SkinShell shell;
  const SumiDesktopBar({super.key, required this.shell});
  @override
  State<SumiDesktopBar> createState() => _SumiDesktopBarState();
}

class _SumiDesktopBarState extends State<SumiDesktopBar> {
  late final _clock = SumiClock(context.read<AudioPlayerHandler>())..active = true;

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SumiNowItem(builder: (context, handler, item) {
        if (item == null) return const SizedBox.shrink();
        final look = SumiLook.of(context), paper = look.paper;
        return DecoratedBox(
          decoration: BoxDecoration(color: paper.paper, border: Border(top: BorderSide(color: paper.line))),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(children: [
              Expanded(
                flex: 3,
                child: Semantics(
                  button: true,
                  label: SumiStrings.openPlayer.of(context),
                  child: SumiTap(
                    sink: false,
                    onTap: () => widget.shell.setPanelOpen(true),
                    child: Row(children: [
                      SizedBox.square(
                        dimension: 56,
                        child: SumiPictogram(artwork: sumiArtworkOf(look, item), paper: paper, radius: 10),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: sumiText(18, paper.text, weight: FontWeight.w700)),
                              Text(item.artist ?? '',
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: sumiText(15, paper.text2)),
                            ]),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SumiTransport(ink: paper.text, paper: paper.paper, play: 52, gap: 10),
              const SizedBox(width: 16),
              Expanded(flex: 4, child: SumiSeek(item: item, clock: _clock, ink: paper.text)),
            ]),
          ),
        );
      });
}

/// Ajustes conserva su pantalla; aquí solo gana la vuelta a Inicio en el móvil.
class SumiSettingsFrame extends StatelessWidget {
  const SumiSettingsFrame({super.key});

  @override
  Widget build(BuildContext context) {
    final shell = SkinShellScope.maybeOf(context);
    if (shell == null || shell.isDesktop) return const SettingsScreen();
    final paper = SumiLook.of(context).paper;
    return SafeArea(
      bottom: false,
      child: Column(children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
            child: SumiTool(
              SumiGlyph.atras,
              label: AppLocalizations.of(context)!.commonBack,
              color: paper.text,
              onTap: () => shell.selectPage(SkinPage.home),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: true, child: const SettingsScreen()),
        ),
      ]),
    );
  }
}

class SumiTitleBar extends StatefulWidget {
  const SumiTitleBar({super.key});
  @override
  State<SumiTitleBar> createState() => _SumiTitleBarState();
}

class _SumiTitleBarState extends State<SumiTitleBar> with WindowListener {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.isMaximized().then((v) {
      if (mounted) setState(() => _maximized = v);
    }, onError: (Object _) {});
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

  @override
  Widget build(BuildContext context) {
    final paper = SumiLook.of(context).paper;
    final ground = paper.isDark ? paper.background : sumiInk;
    final l10n = MaterialLocalizations.of(context);
    void toggle() => _maximized ? windowManager.unmaximize() : windowManager.maximize();
    Widget button(_Caption kind, String label, VoidCallback onTap) => Semantics(
          button: true,
          label: label,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              canRequestFocus: false,
              splashFactory: NoSplash.splashFactory,
              hoverColor: kind == _Caption.close ? const Color(0xFFA5301F) : sumiCut.withValues(alpha: .14),
              child: SizedBox(
                width: 46,
                height: 40,
                child: Center(
                    child: CustomPaint(size: const Size.square(10), painter: _CaptionPainter(kind, _maximized))),
              ),
            ),
          ),
        );
    final spec = desktopTitleBarFor(maximized: _maximized);
    final bar = SizedBox(
      height: spec.height,
      child: ColoredBox(
        color: ground,
        child: Row(children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => windowManager.startDragging(),
              onDoubleTap: toggle,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Text('Heardy',
                      textScaler: TextScaler.noScaling, style: sumiTitle(15, sumiCut).copyWith(decoration: TextDecoration.none)),
                ),
              ),
            ),
          ),
          button(_Caption.minimize, SumiStrings.minimize.of(context), windowManager.minimize),
          button(_Caption.maximize, (_maximized ? SumiStrings.restore : SumiStrings.maximize).of(context), toggle),
          button(_Caption.close, l10n.closeButtonTooltip, windowManager.close),
        ]),
      ),
    );
    if (spec.resizeEdge == 0) return bar;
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

enum _Caption { minimize, maximize, close }

class _CaptionPainter extends CustomPainter {
  final _Caption kind;
  final bool maximized;
  _CaptionPainter(this.kind, this.maximized);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = sumiCut
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    final w = size.width;
    switch (kind) {
      case _Caption.minimize:
        canvas.drawLine(Offset(0, w / 2), Offset(w, w / 2), p);
      case _Caption.maximize:
        if (!maximized) {
          canvas.drawRect(Rect.fromLTWH(.7, .7, w - 1.4, w - 1.4), p);
        } else {
          canvas
            ..drawRect(Rect.fromLTWH(.7, 2.7, w - 3.4, w - 3.4), p)
            ..drawPath(
                Path()
                  ..moveTo(3, .7)
                  ..lineTo(w - .7, .7)
                  ..lineTo(w - .7, w - 3),
                p);
        }
      case _Caption.close:
        canvas
          ..drawLine(Offset.zero, Offset(w, w), p)
          ..drawLine(Offset(w, 0), Offset(0, w), p);
    }
  }

  @override
  bool shouldRepaint(_CaptionPainter old) => old.kind != kind || old.maximized != maximized;
}
