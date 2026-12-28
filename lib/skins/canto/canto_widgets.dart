import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/audio_player_handler.dart';
import '../../services/overlap_view.dart';
import '../../services/stream_queue_logic.dart' show remoteArtUrlFor;
import 'canto_lettering.dart';
import 'canto_logic.dart';
import 'canto_options.dart';
import 'canto_strings.dart';

const double kCantoGutter = 22;

/// La funda cuadrada: la carátula o, si falta, una lisa con su título.
class CantoCover extends StatelessWidget {
  final String artPath;
  final String? artUrl;
  final String title;
  final double size;
  final CantoLook look;

  const CantoCover({super.key, required this.artPath, this.artUrl, required this.title, required this.size, required this.look});

  CantoCover.item(SpineItem s, {Key? key, required double size, required CantoLook look})
      : this(key: key, artPath: s.artPath, artUrl: s.artUrl, title: s.spineTitle, size: size, look: look);

  factory CantoCover.media(MediaItem m, {Key? key, required double size, required CantoLook look}) {
    final path = m.extras?['artPath'] as String? ?? '';
    return CantoCover(
        key: key, artPath: path, artUrl: remoteArtUrlFor(path, m.artUri), title: spineTitleOf(m.title, m.artist ?? ''), size: size, look: look);
  }

  @override
  Widget build(BuildContext context) {
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
    Widget blank(BuildContext _, Object _, StackTrace? _) => _blank();
    final url = artUrl;
    return SizedBox.square(
      dimension: size,
      child: artPath.isNotEmpty
          ? Image.file(File(artPath), fit: BoxFit.cover, cacheHeight: pixels, gaplessPlayback: true, errorBuilder: blank)
          : url != null && url.isNotEmpty
              ? Image.network(url, fit: BoxFit.cover, cacheHeight: pixels, errorBuilder: blank)
              : _blank(),
    );
  }

  Widget _blank() {
    final tones = look.softTones;
    final (base, text) = tones[2 + stableHash(title) % 2];
    return ColoredBox(
      color: base,
      child: ExcludeSemantics(
        child: MediaQuery.withNoTextScaling(
          child: Padding(
            padding: EdgeInsets.all(size * .08),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: size < 40
                  ? Icon(Icons.album_rounded, color: text, size: size * .6)
                  : Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: CantoLettering.heading(look, size * .105, color: text)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lo que se oye ahora (durante un cruce de canciones, la que manda).
class CantoNow extends StatelessWidget {
  final Widget Function(BuildContext context, MediaItem? item) builder;
  const CantoNow({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    return StreamBuilder<MediaItem?>(
      stream: handler.mediaItem,
      initialData: handler.mediaItem.value,
      builder: (context, snapshot) {
        final item = snapshot.data;
        if (item == null) return builder(context, null);
        return ValueListenableBuilder<OverlapView?>(
          valueListenable: handler.overlapView,
          builder: (context, view, _) => builder(context, displayedMediaItem(item, view)),
        );
      },
    );
  }
}

class CantoPlaying extends StatelessWidget {
  final Widget Function(BuildContext context, bool playing) builder;
  const CantoPlaying({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    return StreamBuilder<PlaybackState>(
      stream: handler.playbackState,
      initialData: handler.playbackState.value,
      builder: (context, s) => builder(context, s.data?.playing ?? false),
    );
  }
}

void cantoTogglePlay(BuildContext context) {
  final handler = context.read<AudioPlayerHandler>();
  handler.playbackState.value.playing ? handler.pause() : handler.play();
}

/// Texto subrayado que hace de botón, con 44 de alto.
class CantoLink extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final EdgeInsets padding;
  const CantoLink(this.label, {super.key, required this.onTap, this.selected = false, this.padding = const EdgeInsets.symmetric(horizontal: 8)});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        padding: padding,
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            padding: const EdgeInsets.only(bottom: 2),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: onTap == null ? Colors.transparent : look.ink, width: selected ? 3 : 1))),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: onTap == null ? look.ink2 : look.ink, fontSize: 15, fontWeight: selected ? FontWeight.w800 : FontWeight.w600),
            ),
          ),
        ),
      ),
    );
  }
}

/// El botón redondo de reproducir.
class CantoRound extends StatelessWidget {
  final double size;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const CantoRound({super.key, this.size = 60, required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: look.pop,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(dimension: size, child: Icon(icon, color: look.onPop, size: size * .46)),
          ),
        ),
      ),
    );
  }
}

/// Botón rectangular en el color de acento.
class CantoButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool quiet;
  const CantoButton(this.label, {super.key, required this.onTap, this.quiet = false});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final fill = quiet ? look.barSoft : look.pop;
    return Opacity(
      opacity: onTap == null ? .55 : 1,
      child: Material(
        color: fill,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: quiet ? look.ink : look.onPop, fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cabecera de una sección: volver, título y acciones.
class CantoHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final double size;
  const CantoHeader(this.title, {super.key, this.subtitle, this.onBack, this.actions = const [], this.size = 30});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(onBack == null ? kCantoGutter : 8, 8, 10, 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            if (onBack != null)
              IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: Icon(Icons.arrow_back_rounded, color: look.ink),
                onPressed: onBack,
              ),
            if (onBack != null) const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    header: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(title, maxLines: 1, style: CantoLettering.heading(look, size)),
                    ),
                  ),
                  if (subtitle != null)
                    Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink2, fontSize: 13)),
                ],
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}

/// Aviso centrado para un estante, una lista o una búsqueda sin nada.
class CantoEmpty extends StatelessWidget {
  final String title;
  final String? body;
  final Widget? action;
  const CantoEmpty({super.key, required this.title, this.body, this.action});

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(child: CustomPaint(size: const Size(double.infinity, 64), painter: _GapPainter(look))),
              const SizedBox(height: 18),
              Text(title, style: CantoLettering.heading(look, 22)),
              if (body != null) ...[
                const SizedBox(height: 6),
                Text(body!, style: TextStyle(color: look.ink2, fontSize: 14, height: 1.4)),
              ],
              if (action != null) ...[const SizedBox(height: 18), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Un estante con su hueco.
class _GapPainter extends CustomPainter {
  final CantoLook look;
  _GapPainter(this.look);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    var x = 0.0;
    for (final (i, w) in const [22.0, 14.0, 30.0, -58.0, 18.0, 26.0, 12.0].indexed) {
      if (w > 0) {
        p.color = look.softTones[(i * 2 + 1) % 4].$1;
        canvas.drawRect(Rect.fromLTWH(x, 4, w, size.height - 8), p);
      }
      x += w.abs() + 3;
    }
    canvas.drawRect(Rect.fromLTWH(0, size.height - 4, size.width, 4), p..color = look.line);
  }

  @override
  bool shouldRepaint(_GapPainter old) => old.look.wall != look.wall;
}

typedef CantoAction = ({IconData icon, String label, String? trailing, VoidCallback onTap});

CantoAction cantoAction(IconData icon, String label, VoidCallback onTap, {String? trailing}) =>
    (icon: icon, label: label, trailing: trailing, onTap: onTap);

/// Hoja de papel con acciones.
Future<void> showCantoActions(BuildContext context, {String? title, required List<CantoAction> actions}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(),
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (sheet) {
        final look = CantoLook.of(sheet);
        return ListView(
          shrinkWrap: true,
          padding: EdgeInsets.fromLTRB(0, 14, 0, 14 + MediaQuery.paddingOf(sheet).bottom),
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(kCantoGutter, 6, kCantoGutter, 10),
                child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: CantoLettering.heading(look, 20)),
              ),
            for (final a in actions)
              InkWell(
                onTap: () {
                  Navigator.of(sheet).pop();
                  a.onTap();
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 50),
                  padding: const EdgeInsets.symmetric(horizontal: kCantoGutter, vertical: 8),
                  child: Row(
                    children: [
                      Icon(a.icon, color: look.ink, size: 22),
                      const SizedBox(width: 16),
                      Expanded(child: Text(a.label, style: TextStyle(color: look.ink, fontSize: 16))),
                      if (a.trailing != null)
                        Text(a.trailing!, style: TextStyle(color: look.ink, fontSize: 14, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );

/// Tres libros, el último apoyado: el icono de Estante.
class CantoBooksIcon extends StatelessWidget {
  final Color color;
  final double size;
  final bool filled;
  const CantoBooksIcon({super.key, required this.color, this.size = 24, this.filled = false});

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _BooksPainter(color, filled));
}

class _BooksPainter extends CustomPainter {
  final Color color;
  final bool filled;
  _BooksPainter(this.color, this.filled);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke;
    final line = Paint()
      ..color = color
      ..strokeWidth = 1.8;
    void book(double x, double top) {
      canvas.drawRect(Rect.fromLTWH(x, top, 5, 21 - top), p);
      if (!filled) canvas.drawLine(Offset(x, 16.5), Offset(x + 5, 16.5), line);
    }

    book(3, 3.5);
    book(8.6, 6);
    canvas.translate(14.6, 4.6);
    canvas.rotate(-.22);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 5, 16.2), p);
    if (!filled) canvas.drawLine(const Offset(0, 11.6), const Offset(5, 11.6), line);
  }

  @override
  bool shouldRepaint(_BooksPainter old) => old.color != color || old.filled != filled;
}

String cantoSongCount(BuildContext context, int n) =>
    n == 1 ? CantoStrings.oneSong.of(context) : CantoStrings.songs.of(context, {'n': n});

String cantoClock(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
