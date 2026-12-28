import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../screens/now_playing_route.dart';
import '../../services/audio_player_handler.dart';
import '../../services/overlap_view.dart';
import '../../services/stream_queue_logic.dart';
import '../../widgets/desktop_shell_scope.dart';
import '../skin_page.dart';
import 'bastidor_strings.dart';
import 'rack_kit.dart';
import 'rack_look.dart';

/// Lo que suena, tal como se ve durante una mezcla (cambia a mitad del solape).
class NowBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, AudioPlayerHandler handler, MediaItem? item) builder;
  const NowBuilder({super.key, required this.builder});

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
          return builder(context, handler, item == null ? null : displayedMediaItem(item, view));
        },
      ),
    );
  }
}

/// Estado de reproducción: sonando, aleatorio y repetición.
class PlaybackBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, PlaybackState state) builder;
  const PlaybackBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    return StreamBuilder<PlaybackState>(
      stream: handler.playbackState,
      initialData: handler.playbackState.value,
      builder: (context, snapshot) => builder(context, snapshot.data ?? PlaybackState()),
    );
  }
}

String clock(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

String clockOf(int seconds) => clock(Duration(seconds: seconds));

class ItemCover extends StatelessWidget {
  final MediaItem item;
  final double? size;
  const ItemCover({super.key, required this.item, this.size});

  @override
  Widget build(BuildContext context) {
    final path = item.extras?['artPath'] as String? ?? '';
    return RackCover(path: path, url: remoteArtUrlFor(path, item.artUri), title: item.title, size: size);
  }
}

/// Reproducir o pausar, con su nombre para el lector de pantalla.
class PlayKey extends StatelessWidget {
  final double height, iconSize;
  final bool primary, onWell;
  final EdgeInsets padding;
  const PlayKey({
    super.key,
    this.height = 46,
    this.iconSize = 26,
    this.primary = true,
    this.onWell = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 10),
  });

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    return PlaybackBuilder(
      builder: (context, state) => RackKey(
        icon: state.playing ? Icons.pause_sharp : Icons.play_arrow_sharp,
        tooltip: (state.playing ? BastidorStrings.pause : BastidorStrings.play).of(context),
        height: height,
        iconSize: iconSize,
        primary: primary,
        onWell: onWell,
        padding: padding,
        onPressed: () => state.playing ? handler.pause() : handler.play(),
      ),
    );
  }
}

/// Reconstruye con la fracción sonada, sólo cuando cambia de píxel.
class ProgressLine extends StatelessWidget {
  final MediaItem item;
  final double height;
  const ProgressLine({super.key, required this.item, this.height = 3});

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final handler = context.read<AudioPlayerHandler>();
    final total = item.duration?.inMilliseconds ?? 0;
    return RepaintBoundary(
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, box) => StreamBuilder<int>(
            stream: handler.player.positionStream
                .map((d) => total == 0 ? 0 : (d.inMilliseconds / total * box.maxWidth).round())
                .distinct(),
            builder: (context, snapshot) => Align(
              alignment: Alignment.centerLeft,
              child: Container(width: (snapshot.data ?? 0).toDouble().clamp(0, box.maxWidth), color: p.lamp),
            ),
          ),
        ),
      ),
    );
  }
}

/// La franja oscura con lo que suena.
class RackMiniBar extends StatelessWidget {
  const RackMiniBar({super.key});

  @override
  Widget build(BuildContext context) {
    if (DesktopShellScope.maybeOf(context) != null) return const SizedBox.shrink();
    final p = RackLook.of(context).paint;
    return NowBuilder(
      builder: (context, handler, item) {
        if (item == null) return const SizedBox.shrink();
        return Material(
          color: p.well,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ProgressLine(item: item),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 62),
              child: Row(children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      key: const Key('bastidor_mini_open'),
                      onTap: () => openPanel(context),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
                        child: Row(children: [
                          ItemCover(item: item, size: 44),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: RackType.row(p.wellInk, size: 16)),
                                const SizedBox(height: 1),
                                Text(item.artist ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: RackType.body(p.wellInk2, size: 13)),
                              ],
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
                const PlayKey(primary: false),
                const SizedBox(width: 10),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

/// Abre el panel también desde una ruta empujada, que no tiene armazón encima.
void openPanel(BuildContext context) {
  final shell = SkinShellScope.maybeOf(context);
  shell == null ? Navigator.of(context).push(nowPlayingRoute()) : shell.openNowPlaying();
}

/// Una pantalla empujada: chasis, cabecera con «volver» y el mini reproductor.
class RackScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget body;
  final Key? backKey;
  final bool mini;

  const RackScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.body,
    this.backKey,
    this.mini = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    return Scaffold(
      backgroundColor: p.chassis,
      body: SafeArea(
        bottom: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RackHeader(
            title: title,
            subtitle: subtitle,
            leading: RackBack(key: backKey),
            actions: actions,
          ),
          Expanded(child: body),
          if (mini) const RackMiniBar(),
          if (mini) ColoredBox(color: p.well, child: SizedBox(height: MediaQuery.paddingOf(context).bottom)),
        ]),
      ),
    );
  }
}

class RackBack extends StatelessWidget {
  final VoidCallback? onPressed;
  const RackBack({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) => RackKey(
        icon: Icons.arrow_back_sharp,
        tooltip: AppLocalizations.of(context)!.commonBack,
        onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
      );
}
