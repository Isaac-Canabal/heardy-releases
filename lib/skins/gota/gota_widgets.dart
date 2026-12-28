import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/playlist.dart';
import '../../providers/music_provider.dart';
import '../../providers/skin_provider.dart';
import '../../services/database_helper.dart';
import '../skin.dart';
import '../skin_options.dart';
import 'gota_blob.dart';
import 'gota_character.dart';
import 'gota_icons.dart';
import 'gota_palette.dart';
import 'gota_pictograms.dart';
import 'gota_strings.dart';

const kGotaEase = Cubic(.23, 1, .32, 1);

/// Botón base: foco y teclado de `InkWell` y un leve hundimiento al pulsar.
class GotaTap extends StatefulWidget {
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double radius;
  final String? label;
  final bool tooltip;
  final bool? selected;
  final bool sink;
  final Widget child;

  const GotaTap({
    super.key,
    required this.onTap,
    this.onLongPress,
    this.radius = 24,
    this.label,
    this.tooltip = false,
    this.selected,
    this.sink = true,
    required this.child,
  });

  @override
  State<GotaTap> createState() => _GotaTapState();
}

class _GotaTapState extends State<GotaTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    Widget child = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(widget.radius),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onSecondaryTap: widget.onLongPress,
        onHighlightChanged: widget.sink ? (v) => setState(() => _down = v) : null,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: tones.accent.withValues(alpha: .14),
        focusColor: tones.mark.withValues(alpha: .32),
        child: widget.child,
      ),
    );
    if (widget.sink) {
      child = AnimatedScale(
        scale: _down ? .96 : 1,
        duration: const Duration(milliseconds: 140),
        curve: kGotaEase,
        child: child,
      );
    }
    child = Semantics(
      button: true,
      enabled: widget.onTap != null,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: widget.label != null,
      onTap: widget.label != null ? widget.onTap : null,
      onLongPress: widget.label != null ? widget.onLongPress : null,
      container: true,
      child: child,
    );
    return widget.tooltip && widget.label != null
        ? Tooltip(message: widget.label!, excludeFromSemantics: true, child: child)
        : child;
  }
}

/// Botón redondo. Con [outline] lleva el aro fino del tema; con [fill], relleno.
class GotaRound extends StatelessWidget {
  final GotaIcons icon;
  final String label;
  final VoidCallback? onTap;
  final bool outline;
  final Color? fill;
  final Color? color;
  final double size;
  final double? iconSize;
  final int badge;

  const GotaRound(
    this.icon, {
    super.key,
    required this.label,
    required this.onTap,
    this.outline = true,
    this.fill,
    this.color,
    this.size = 48,
    this.iconSize,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final color = this.color ?? tones.text;
    Widget button = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: outline && fill == null ? Border.all(color: color, width: 1.8) : null,
      ),
      child: GotaIcon(icon, color: color, size: iconSize ?? size * .5),
    );
    if (badge > 0) {
      button = Badge(
        label: Text(badge > 99 ? '99+' : '$badge', textScaler: TextScaler.noScaling),
        backgroundColor: tones.accent,
        textColor: tones.onAccent,
        child: button,
      );
    }
    return Opacity(
      opacity: onTap == null ? .4 : 1,
      child: GotaTap(
        onTap: onTap,
        radius: size / 2,
        label: badge > 0 ? '$label, $badge' : label,
        tooltip: true,
        child: button,
      ),
    );
  }
}

class GotaPill extends StatelessWidget {
  final String label;
  final GotaIcons? icon;
  final VoidCallback? onTap;

  /// Relleno de acento; si no, sólo el contorno en [color].
  final bool accent;

  /// Relleno de tinta con texto blanco (opción elegida).
  final bool selected;
  final Color? color;
  final bool big;

  const GotaPill(
    this.label, {
    super.key,
    this.icon,
    required this.onTap,
    this.accent = false,
    this.selected = false,
    this.color,
    this.big = false,
  });

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final color = accent ? tones.onAccent : (selected ? Colors.white : this.color ?? tones.text);
    final fill = accent ? tones.accent : (selected ? tones.ink : null);
    return Opacity(
      opacity: onTap == null ? .5 : 1,
      child: GotaTap(
        onTap: onTap,
        radius: 32,
        label: label,
        selected: selected ? true : null,
        child: Container(
          constraints: BoxConstraints(minHeight: big ? 58 : 48),
          padding: EdgeInsets.fromLTRB(icon == null ? 22 : 18, 8, 22, 8),
          decoration: ShapeDecoration(
            color: fill,
            shape: StadiumBorder(side: BorderSide(color: fill ?? color, width: 1.8)),
          ),
          child: Row(
            mainAxisSize: big ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[GotaIcon(icon!, color: color), const SizedBox(width: 10)],
              Flexible(
                child: Text(label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: big ? GotaType.heading(18, color) : GotaType.strong(16, color)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Selector de una opción entre pocas.
class GotaSegments<T> extends StatelessWidget {
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  final Color? color;
  final Key Function(T value)? keyOf;

  const GotaSegments({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.color,
    this.keyOf,
  });

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final color = this.color ?? tones.text;
    return Container(
      decoration: ShapeDecoration(shape: StadiumBorder(side: BorderSide(color: color, width: 1.8))),
      padding: const EdgeInsets.all(3),
      child: Row(
        children: [
          for (final entry in options.entries)
            Expanded(
              child: GotaTap(
                key: keyOf?.call(entry.key),
                sink: false,
                selected: entry.key == value,
                label: entry.value,
                onTap: () => onChanged(entry.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: kGotaEase,
                  constraints: const BoxConstraints(minHeight: 44),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  decoration: ShapeDecoration(
                    color: entry.key == value ? tones.accent : tones.accent.withValues(alpha: 0),
                    shape: const StadiumBorder(),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(entry.value,
                        style: GotaType.strong(15, entry.key == value ? tones.onAccent : color)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// El círculo de una canción: su carátula o, si no tiene, su mancha de tinta.
class GotaCover extends StatelessWidget {
  final String seed;
  final String artPath;
  final String? artUrl;
  final double size;

  /// Aro propio; null usa el fino del tema (ninguno de noche).
  final BorderSide? ring;

  /// Versión sumergida en la tinta: la mancha en blanco.
  final bool wet;

  const GotaCover({
    super.key,
    required this.seed,
    this.artPath = '',
    this.artUrl,
    required this.size,
    this.ring,
    this.wet = false,
  });

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final side = ring ??
        (wet
            ? const BorderSide(color: Colors.white, width: 2)
            : tones.isNight
                ? BorderSide.none
                : BorderSide(color: tones.source.ink, width: 1.8));
    final blob = _BlobDisc(seed: seed, tones: tones, wet: wet, size: size);
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final url = artUrl;
    Widget image;
    if (artPath.isNotEmpty) {
      // Sin `existsSync`: en una lista larga serían cientos de accesos a disco.
      image = Image.file(File(artPath),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheHeight: pixels,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => blob);
    } else if (url != null && url.isNotEmpty) {
      image = Image.network(url,
          width: size, height: size, fit: BoxFit.cover, cacheHeight: pixels, errorBuilder: (_, __, ___) => blob);
    } else {
      image = blob;
    }
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ShapeDecoration(shape: CircleBorder(side: side)),
          child: ClipOval(child: image),
        ),
      ),
    );
  }
}

class _BlobDisc extends StatelessWidget {
  const _BlobDisc({required this.seed, required this.tones, required this.wet, required this.size});
  final String seed;
  final GotaTones tones;
  final bool wet;
  final double size;

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(size: Size.square(size), painter: _BlobPainter(seed, tones, wet)));
}

class _BlobPainter extends CustomPainter {
  const _BlobPainter(this.seed, this.tones, this.wet);
  final String seed;
  final GotaTones tones;
  final bool wet;

  @override
  void paint(Canvas canvas, Size size) {
    final blob = GotaBlob.of(seed);
    canvas.drawRect(Offset.zero & size, Paint()..color = wet ? tones.ink : discGround(tones, blob.tone));
    canvas.translate(size.width * .12, size.height * .12);
    canvas.scale(size.width * .76 / 100);
    canvas.drawPath(blob.path, Paint()..color = wet ? Colors.white : tones.source.ink);
  }

  @override
  bool shouldRepaint(_BlobPainter old) => old.seed != seed || old.tones != tones || old.wet != wet;
}

Color discGround(GotaTones tones, int tone) => switch (tone) {
      0 => tones.soft,
      1 => tones.accent,
      _ => Colors.white,
    };

/// Qué muestra el círculo de una playlist: lo elegido para ella o, si nada, la
/// carátula (con la opción general) o su dibujo automático.
({GotaPictogram? pictogram, bool cover}) gotaPlaylistFace(SkinOptions options, String playlistId) {
  final chosen = options.object(GotaOptions.icons)[playlistId];
  if (chosen == GotaOptions.coverChoice) return (pictogram: null, cover: true);
  for (final p in GotaPictogram.values) {
    if (p.name == chosen) return (pictogram: p, cover: false);
  }
  return (pictogram: null, cover: options.flag(GotaOptions.covers));
}

class GotaPlaylistDisc extends StatefulWidget {
  final Playlist playlist;
  final double size;
  final BorderSide? ring;
  const GotaPlaylistDisc({super.key, required this.playlist, required this.size, this.ring});

  @override
  State<GotaPlaylistDisc> createState() => _GotaPlaylistDiscState();
}

class _GotaPlaylistDiscState extends State<GotaPlaylistDisc> {
  ({String? path, String? url})? _cover;
  Object? _loadedFor;

  void _load(Object key) {
    if (_loadedFor == key) return;
    _loadedFor = key;
    DatabaseHelper.instance.getPlaylistSummary(widget.playlist.id).then((s) {
      if (mounted) setState(() => _cover = (path: s.coverArtPath, url: s.thumbnailUrl));
    }).catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final options = context.select<SkinProvider, SkinOptions>((s) => s.optionsOf(SkinId.gota));
    final face = gotaPlaylistFace(options, widget.playlist.id);
    final pictogram = face.pictogram ?? GotaPictogram.forId(widget.playlist.id);
    if (face.cover) {
      _load((widget.playlist.id, context.select<MusicProvider, int>((m) => m.librarySongsVersion)));
      final cover = _cover;
      if (cover != null && ((cover.path ?? '').isNotEmpty || (cover.url ?? '').isNotEmpty)) {
        return GotaCover(
          seed: widget.playlist.id,
          artPath: cover.path ?? '',
          artUrl: cover.url,
          size: widget.size,
          ring: widget.ring,
        );
      }
    }
    return GotaPictogramDisc(pictogram, size: widget.size, ring: widget.ring, tones: tones);
  }
}

class GotaPictogramDisc extends StatelessWidget {
  final GotaPictogram pictogram;
  final double size;
  final BorderSide? ring;
  final GotaTones tones;
  const GotaPictogramDisc(this.pictogram, {super.key, required this.size, this.ring, required this.tones});

  @override
  Widget build(BuildContext context) {
    final ground = discGround(tones, pictogram.tone);
    final side =
        ring ?? (tones.isNight ? BorderSide.none : BorderSide(color: tones.source.ink, width: 1.8));
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: ShapeDecoration(color: ground, shape: CircleBorder(side: side)),
        child: CustomPaint(
          size: Size.square(size * .78),
          painter: GotaPictogramPainter(pictogram, tones.source.ink, ground),
        ),
      ),
    );
  }
}

/// Fila de canción. La que suena va rellena de tinta.
class GotaRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final String? time;
  final Widget? trailing;
  final bool active;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const GotaRow({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.time,
    this.trailing,
    this.active = false,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final color = active ? Colors.white : tones.text;
    final soft = active ? Colors.white.withValues(alpha: .87) : tones.muted;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: DecoratedBox(
        decoration: ShapeDecoration(color: active ? tones.ink : null, shape: const StadiumBorder()),
        child: Row(
          children: [
            Expanded(
              child: GotaTap(
                onTap: onTap,
                onLongPress: onLongPress,
                radius: 32,
                sink: false,
                selected: active ? true : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 64),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(8, 6, trailing == null ? 18 : 6, 6),
                    child: Row(
                      children: [
                        leading,
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title,
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: GotaType.strong(16, color)),
                              if (subtitle != null)
                                Text(subtitle!,
                                    maxLines: 1, overflow: TextOverflow.ellipsis, style: GotaType.text(14, soft)),
                            ],
                          ),
                        ),
                        if (time != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: Text(time!, style: GotaType.figures(GotaType.text(14, soft))),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (trailing != null) IconTheme.merge(data: IconThemeData(color: color), child: trailing!),
          ],
        ),
      ),
    );
  }
}

/// Aro de progreso alrededor de [child].
class GotaRing extends StatelessWidget {
  final double value;
  final double size;
  final double stroke;
  final Widget child;
  const GotaRing({super.key, required this.value, required this.size, this.stroke = 4, required this.child});

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    return CustomPaint(
      painter: _RingPainter(value, stroke, tones.mark, tones.line),
      child: SizedBox.square(dimension: size, child: Center(child: child)),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value, this.stroke, this.color, this.track);
  final double value, stroke;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawOval(rect, paint);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * value.clamp(0, 1), false, paint..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color || old.track != track;
}

/// Hoja inferior con título y botón de cerrar.
Future<T?> showGotaSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) {
  final tones = GotaTones.resolve(context.read<SkinProvider>().optionsOf(SkinId.gota));
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: tones.veil,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (sheet) {
      final tones = GotaTones.of(sheet);
      return Container(
        decoration: BoxDecoration(
          color: tones.paper,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(title,
                            maxLines: 2, overflow: TextOverflow.ellipsis, style: GotaType.title(24, tones.text)),
                      ),
                    ),
                    GotaRound(GotaIcons.close,
                        label: GotaStrings.close.of(sheet), onTap: () => Navigator.of(sheet).pop()),
                  ],
                ),
              ),
              Flexible(child: SingleChildScrollView(child: builder(sheet))),
              const SizedBox(height: 16),
            ],
          ),
        ),
      );
    },
  );
}

/// Acción dentro de una hoja.
class GotaAction extends StatelessWidget {
  final GotaIcons icon;
  final String label;
  final String? detail;
  final VoidCallback? onTap;
  final Color? color;
  final Widget? trailing;
  const GotaAction(this.icon, this.label, {super.key, this.detail, required this.onTap, this.color, this.trailing});

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final color = this.color ?? tones.text;
    return GotaTap(
      onTap: onTap,
      sink: false,
      radius: 20,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
          child: Row(
            children: [
              GotaIcon(icon, color: color),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: GotaType.strong(16.5, color)),
                    if (detail != null) Text(detail!, style: GotaType.text(14, tones.muted)),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

class GotaSwitchRow extends StatelessWidget {
  final String label;
  final String? detail;
  final bool value;
  final ValueChanged<bool> onChanged;
  const GotaSwitchRow({super.key, required this.label, this.detail, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        child: GotaTap(
          sink: false,
          radius: 20,
          onTap: () => onChanged(!value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: GotaType.strong(16, tones.text)),
                        if (detail != null) Text(detail!, style: GotaType.text(14, tones.muted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 54,
                    height: 32,
                    padding: const EdgeInsets.all(5),
                    alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                    decoration: ShapeDecoration(
                      color: value ? tones.accent : tones.accent.withValues(alpha: 0),
                      shape: StadiumBorder(side: BorderSide(color: tones.text, width: 1.8)),
                    ),
                    child: Container(
                      width: 22,
                      decoration:
                          BoxDecoration(shape: BoxShape.circle, color: value ? tones.onAccent : tones.text),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Estado vacío: un charco contento y lo que se puede hacer.
class GotaEmpty extends StatelessWidget {
  final String title;
  final String? body;
  final Widget? action;
  const GotaEmpty({super.key, required this.title, this.body, this.action});

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tones.character)
            // El dibujo ocupa sólo la parte baja de su lienzo.
            const ClipRect(
              child: Align(
                alignment: Alignment.bottomCenter,
                heightFactor: .42,
                child: GotaCharacter(GotaPose.puddle, width: 180),
              ),
            ),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: GotaType.heading(22, tones.text)),
          if (body != null) ...[
            const SizedBox(height: 8),
            Text(body!, textAlign: TextAlign.center, style: GotaType.text(16, tones.muted)),
          ],
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    );
  }
}

/// Barra de estado legible sobre lo que haya detrás.
class GotaStatusBar extends StatelessWidget {
  final bool onDark;
  final Widget child;
  const GotaStatusBar({super.key, required this.onDark, required this.child});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: (onDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: GotaTones.of(context).paper),
        child: child,
      );
}

/// Cabecera de una sección que no está en la navegación o de una ruta propia.
class GotaPageHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final Key? backKey;
  final List<Widget> actions;
  const GotaPageHeader({super.key, required this.title, this.onBack, this.backKey, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Row(
        children: [
          if (onBack != null) ...[
            GotaRound(GotaIcons.back, key: backKey, label: GotaStrings.back.of(context), onTap: onBack),
            const SizedBox(width: 14),
          ] else
            const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: GotaType.title(onBack == null ? 34 : 28, tones.text)),
            ),
          ),
          for (final action in actions) Padding(padding: const EdgeInsets.only(left: 8), child: action),
        ],
      ),
    );
  }
}

/// Campo de texto con forma de píldora.
class GotaField extends StatelessWidget {
  final Key? fieldKey;
  final TextEditingController? controller;
  final String hint;
  final GotaIcons icon;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final Widget? trailing;
  final TextInputAction action;
  const GotaField({
    super.key,
    this.fieldKey,
    this.controller,
    required this.hint,
    this.icon = GotaIcons.search,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.trailing,
    this.action = TextInputAction.search,
  });

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(29), borderSide: BorderSide(color: color, width: width));
    return TextField(
      key: fieldKey,
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      autofocus: autofocus,
      textInputAction: action,
      style: GotaType.text(17, tones.text),
      cursorColor: tones.mark,
      decoration: InputDecoration(
        filled: false,
        hintText: hint,
        hintMaxLines: 1,
        hintStyle: GotaType.text(17, tones.muted),
        contentPadding: const EdgeInsets.symmetric(vertical: 17, horizontal: 20),
        prefixIcon: Padding(
          padding: const EdgeInsetsDirectional.only(start: 20, end: 12),
          child: GotaIcon(icon, color: tones.text),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 56, minHeight: 24),
        suffixIcon: trailing,
        border: border(tones.text, 1.8),
        enabledBorder: border(tones.text, 1.8),
        focusedBorder: border(tones.mark, 3),
      ),
    );
  }
}
