import 'dart:io';

import 'package:flutter/material.dart';

import 'noir_style.dart';

const _dir = 'assets/skins/noir';

/// Ilustraciones que hacen de portada cuando una playlist o canción no tiene.
const kNoirScenes = [
  'luna', 'gris', 'ciudad', 'coche', 'dunas', 'flores', 'faro', 'humo', //
  'bosque', 'creciente', 'ventana', 'perdida', 'entreno', 'escritorio', 'mini', 'etiqueta',
];

/// Siempre la misma ilustración para el mismo id, en cualquier dispositivo
/// (`hashCode` no lo garantiza entre versiones).
String noirSceneFor(String id) {
  var hash = 0x811C9DC5;
  for (final unit in id.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
  }
  hash ^= hash >> 15;
  return kNoirScenes[hash % kNoirScenes.length];
}

/// Una ilustración del tema con la luz del acento elegido.
class NoirArt extends StatelessWidget {
  final String name;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final int? cacheWidth;
  final double opacity;

  const NoirArt(
    this.name, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.cacheWidth,
    this.opacity = 1,
  });

  @override
  Widget build(BuildContext context) {
    final matrix = noirArtMatrix(NoirLook.of(context).accent);
    final image = Image.asset(
      '$_dir/$name.webp',
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      cacheWidth: cacheWidth,
      opacity: opacity == 1 ? null : AlwaysStoppedAnimation(opacity),
      excludeFromSemantics: true,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
    );
    return matrix == null ? image : ColorFiltered(colorFilter: ColorFilter.matrix(matrix), child: image);
  }
}

/// La portada real, teñida si se pidió, o la ilustración que le toca a [seed].
/// Ocupa lo que le den si [size] es null.
class NoirCover extends StatelessWidget {
  final String? path;
  final String? url;
  final String seed;
  final double? size;
  final double radius;

  /// Ancho al que se decodifica, en píxeles lógicos.
  final double decode;

  const NoirCover({
    super.key,
    this.path,
    this.url,
    required this.seed,
    this.size,
    this.radius = 0,
    double? decode,
  }) : decode = decode ?? size ?? 320;

  @override
  Widget build(BuildContext context) {
    final px = (decode * MediaQuery.devicePixelRatioOf(context)).round().clamp(48, 1200);
    final art = NoirArt(noirSceneFor(seed), width: size, height: size, cacheWidth: px.clamp(48, 640));
    Widget fallback(BuildContext _, Object __, StackTrace? ___) => art;
    final hasPath = path != null && path!.isNotEmpty;
    final hasUrl = url != null && url!.isNotEmpty;
    Widget child = art;
    if (hasPath || hasUrl) {
      child = hasPath
          ? Image.file(File(path!),
              width: size,
              height: size,
              cacheWidth: px,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              errorBuilder: fallback)
          : Image.network(url!,
              width: size,
              height: size,
              cacheWidth: px,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              errorBuilder: fallback);
      final look = NoirLook.of(context);
      if (look.tintCovers) {
        child = ColorFiltered(colorFilter: ColorFilter.matrix(noirCoverMatrix(look.accent)), child: child);
      }
    }
    return radius == 0 ? child : ClipRRect(borderRadius: BorderRadius.circular(radius), child: child);
  }
}

/// Un degradado sobre una imagen para que se funda con el fondo.
class NoirFade extends StatelessWidget {
  final Alignment from;
  final Alignment to;
  final Color color;
  final List<double> stops;
  const NoirFade({
    super.key,
    this.from = Alignment.topCenter,
    this.to = Alignment.bottomCenter,
    this.color = NoirColors.ground,
    this.stops = const [.45, 1],
  });

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: from, end: to, colors: [color.withValues(alpha: 0), color], stops: stops),
          ),
          child: const SizedBox.expand(),
        ),
      );
}
