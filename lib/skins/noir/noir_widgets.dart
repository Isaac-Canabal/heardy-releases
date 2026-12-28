import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/song.dart';
import '../../services/audio_player_handler.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import 'noir_art.dart';
import 'noir_icons.dart';
import 'noir_strings.dart';
import 'noir_style.dart';

/// Pulsable con el gesto de la maqueta: cede un poco al tocarlo. Con teclado
/// muestra un anillo del acento.
class NoirPress extends StatefulWidget {
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final GestureTapUpCallback? onSecondaryTapUp;
  final Widget child;
  final String? label;
  final bool selected;
  final BorderRadius radius;
  final bool scale;
  final bool tooltip;

  const NoirPress({
    super.key,
    required this.onTap,
    this.onLongPress,
    this.onSecondaryTapUp,
    required this.child,
    this.label,
    this.selected = false,
    this.radius = const BorderRadius.all(Radius.circular(12)),
    this.scale = true,
    this.tooltip = false,
  });

  @override
  State<NoirPress> createState() => _NoirPressState();
}

class _NoirPressState extends State<NoirPress> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final still = noirReducedMotion(context) || !widget.scale;
    Widget child = Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onSecondaryTapUp: widget.onSecondaryTapUp,
        onHighlightChanged: (v) => setState(() => _down = v),
        borderRadius: widget.radius,
        splashColor: AppColors.ink(.05),
        highlightColor: Colors.transparent,
        hoverColor: AppColors.ink(.05),
        focusColor: AppTheme.primaryLight.withValues(alpha: .22),
        child: AnimatedScale(
          scale: _down && !still ? .97 : 1,
          duration: const Duration(milliseconds: 140),
          curve: kNoirOut,
          child: widget.child,
        ),
      ),
    );
    if (widget.label != null) {
      child = Semantics(
        button: true,
        enabled: widget.onTap != null,
        selected: widget.selected ? true : null,
        label: widget.label,
        excludeSemantics: true,
        onTap: widget.onTap,
        child: child,
      );
      if (widget.tooltip) child = Tooltip(message: widget.label!, excludeFromSemantics: true, child: child);
    }
    return child;
  }
}

/// Icono suelto con 44 px de toque.
class NoirIconButton extends StatelessWidget {
  final NoirGlyph glyph;
  final String label;
  final VoidCallback? onTap;
  final double size;
  final double box;
  final Color? color;
  final bool active;

  const NoirIconButton(this.glyph,
      {super.key, required this.label, required this.onTap, this.size = 24, this.box = 44, this.color, this.active = false});

  @override
  Widget build(BuildContext context) {
    final look = NoirLook.of(context);
    return NoirPress(
      onTap: onTap,
      label: label,
      tooltip: true,
      selected: active,
      radius: BorderRadius.circular(box / 2),
      child: SizedBox.square(
        dimension: box,
        child: Center(
          child: NoirIcon(
            glyph,
            size: size,
            color: active
                ? AppTheme.primaryLight
                : (color ?? AppColors.onSurface).withValues(alpha: onTap == null ? .32 : null),
            glow: active ? look.glowColor(.6) : null,
          ),
        ),
      ),
    );
  }
}

/// Botón redondo de 38 (44 de toque), con aviso opcional.
class NoirRound extends StatelessWidget {
  final NoirGlyph glyph;
  final String label;
  final VoidCallback? onTap;
  final bool dot;
  final bool filled;
  final bool dark;
  const NoirRound(this.glyph,
      {super.key, required this.label, required this.onTap, this.dot = false, this.filled = false, this.dark = false});

  @override
  Widget build(BuildContext context) => NoirPress(
        onTap: onTap,
        label: label,
        tooltip: true,
        radius: BorderRadius.circular(22),
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: SizedBox.square(
              dimension: 38,
              child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? AppTheme.primary : (dark ? const Color(0x99040203) : const Color(0x08FFFFFF)),
                    border: filled ? null : Border.all(color: NoirColors.line),
                    boxShadow: filled ? [BoxShadow(color: NoirLook.of(context).glowColor(.35), blurRadius: 14)] : null,
                  ),
                ),
                Center(child: NoirIcon(glyph, size: 20, color: filled ? AppColors.onPrimary : AppColors.onSurface)),
                if (dot)
                  Positioned(
                    top: 1,
                    right: 1,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: AppTheme.primaryLight),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );
}

/// Reproducir/pausar dentro de un aro del acento.
class NoirRingPlay extends StatelessWidget {
  final double size;
  final bool playing;
  final String label;
  final VoidCallback? onTap;
  final double stroke;
  const NoirRingPlay(
      {super.key, this.size = 30, this.playing = false, required this.label, required this.onTap, this.stroke = 1.3});

  @override
  Widget build(BuildContext context) {
    final look = NoirLook.of(context);
    final box = size < 44 ? 44.0 : size;
    return NoirPress(
      onTap: onTap,
      label: label,
      tooltip: true,
      radius: BorderRadius.circular(box / 2),
      child: SizedBox.square(
        dimension: box,
        child: Center(
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xB3080405),
              border: Border.all(color: AppTheme.primaryLight, width: stroke),
              boxShadow: [BoxShadow(color: look.glowColor(size > 50 ? .38 : .22), blurRadius: size * .3)],
            ),
            child: NoirIcon(playing ? NoirGlyph.pause : NoirGlyph.play, size: size * .5),
          ),
        ),
      ),
    );
  }
}

/// Título grande con la última palabra en el acento.
class NoirHeadline extends StatelessWidget {
  final String text;
  final String accent;
  final double size;
  const NoirHeadline(this.text, this.accent, {super.key, this.size = 41});

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        label: '${text.replaceAll('\n', ' ')}$accent',
        excludeSemantics: true,
        child: Text.rich(
          TextSpan(text: text, children: [
            TextSpan(text: accent, style: TextStyle(color: AppTheme.primaryLight)),
          ]),
          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
          style: noirSerif(size, height: .98),
        ),
      );
}

/// Título de sección con «Ver todo».
class NoirSection extends StatelessWidget {
  final String title;
  final VoidCallback? onMore;
  final Widget? trailing;
  const NoirSection(this.title, {super.key, this.onMore, this.trailing});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: noirSans(17.5, weight: FontWeight.w500)),
            ),
          ),
          if (trailing != null) trailing!,
          if (onMore != null)
            NoirPress(
              onTap: onMore,
              label: '${NoirStrings.seeAll.of(context)}: $title',
              child: SizedBox(
                height: 44,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const SizedBox(width: 6),
                  Text(NoirStrings.seeAll.of(context), style: noirSans(12.5, color: NoirColors.soft)),
                  const SizedBox(width: 8),
                  Container(
                    width: 21,
                    height: 21,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x12FFFFFF)),
                    child: const NoirIcon(NoirGlyph.next, size: 13),
                  ),
                ]),
              ),
            ),
        ]),
      );
}

/// Pastilla de filtro.
class NoirChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const NoirChip({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => NoirPress(
        onTap: onTap,
        label: label,
        selected: selected,
        radius: BorderRadius.circular(17),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? AppTheme.primary : const Color(0xFF120C0D),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: selected ? Colors.transparent : NoirColors.line),
              boxShadow: selected ? [BoxShadow(color: NoirLook.of(context).glowColor(.4), blurRadius: 12)] : null,
            ),
            child: Text(label,
                style: noirSans(13,
                    weight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? AppColors.onPrimary : AppColors.onSurface)),
          ),
          ),
        ),
      );
}

/// Selector de varias opciones con relleno del acento.
class NoirSegments<T> extends StatelessWidget {
  final Map<T, String> items;
  final T value;
  final ValueChanged<T> onChanged;
  final String Function(T value)? keyOf;
  const NoirSegments({super.key, required this.items, required this.value, required this.onChanged, this.keyOf});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: NoirColors.card,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: NoirColors.line),
        ),
        child: Row(children: [
          for (final e in items.entries)
            Expanded(
              child: NoirPress(
                key: keyOf == null ? null : Key(keyOf!(e.key)),
                onTap: () => onChanged(e.key),
                label: e.value,
                selected: e.key == value,
                radius: BorderRadius.circular(22),
                child: AnimatedContainer(
                  duration: Duration(milliseconds: noirReducedMotion(context) ? 0 : 180),
                  curve: kNoirOut,
                  constraints: const BoxConstraints(minHeight: 44),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: e.key == value ? AppTheme.primary : AppTheme.primary.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text(e.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: noirSans(14,
                          weight: e.key == value ? FontWeight.w600 : FontWeight.w400,
                          color: e.key == value ? AppColors.onPrimary : NoirColors.soft)),
                ),
              ),
            ),
        ]),
      );
}

/// Botón principal relleno o de contorno.
class NoirButton extends StatelessWidget {
  final String label;
  final NoirGlyph? glyph;
  final VoidCallback? onTap;
  final bool filled;
  final bool expand;
  const NoirButton(this.label, {super.key, this.glyph, required this.onTap, this.filled = true, this.expand = false});

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    final color = filled && on ? AppColors.onPrimary : AppColors.onSurface.withValues(alpha: on ? 1 : .5);
    return NoirPress(
      onTap: onTap,
      label: label,
      radius: BorderRadius.circular(23),
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        width: expand ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: BoxDecoration(
          color: filled ? (on ? AppTheme.primary : const Color(0xFF1C1415)) : const Color(0x08FFFFFF),
          borderRadius: BorderRadius.circular(23),
          border: filled ? null : Border.all(color: NoirColors.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          if (glyph != null) ...[NoirIcon(glyph!, size: 19, color: color), const SizedBox(width: 8)],
          Flexible(
            child: Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: noirSans(14, weight: FontWeight.w600, color: color)),
          ),
        ]),
      ),
    );
  }
}

/// Campo de búsqueda o de enlace en forma de pastilla.
InputDecoration noirField(String hint, {Widget? prefix, Widget? suffix}) => InputDecoration(
      hintText: hint,
      hintStyle: noirSans(14, color: NoirColors.soft),
      hintMaxLines: 1,
      prefixIcon: prefix == null ? null : Center(widthFactor: 1, child: prefix),
      suffixIcon: suffix,
      prefixIconConstraints: const BoxConstraints(minWidth: 46, maxHeight: 46),
      suffixIconConstraints: const BoxConstraints(minWidth: 46, maxHeight: 46),
      filled: true,
      fillColor: const Color(0xFF100B0C),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      isDense: true,
      border: _border(NoirColors.line),
      enabledBorder: _border(NoirColors.line),
      focusedBorder: _border(AppTheme.primaryLight),
    );

OutlineInputBorder _border(Color c) =>
    OutlineInputBorder(borderRadius: BorderRadius.circular(23), borderSide: BorderSide(color: c));

/// Fila de canción, artista o resultado. La fuente de verdad de los toques es
/// quien la usa; aquí sólo está el aspecto.
class NoirRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String subtitle;
  final String? time;
  final bool active;
  final List<Widget> trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool dimmed;

  const NoirRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle = '',
    this.time,
    this.active = false,
    this.trailing = const [],
    this.onTap,
    this.onLongPress,
    this.dimmed = false,
  });

  @override
  Widget build(BuildContext context) => NoirPress(
        onTap: onTap,
        onLongPress: onLongPress,
        onSecondaryTapUp: onLongPress == null ? null : (_) => onLongPress!(),
        scale: false,
        child: Opacity(
          opacity: dimmed ? .55 : 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                if (leading != null) ...[leading!, const SizedBox(width: 13)],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: noirSans(15, color: active ? AppTheme.primaryLight : null)),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(subtitle,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(12.5, color: NoirColors.soft)),
                      ],
                    ],
                  ),
                ),
                if (time != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Text(time!,
                        style: noirSans(12.5, color: NoirColors.faint).copyWith(fontFeatures: kNoirFigures)),
                  ),
                ...trailing,
              ]),
            ),
          ),
        ),
      );
}

/// Fila de una canción de la biblioteca; sabe si es la que suena.
class NoirSongRow extends StatelessWidget {
  final Song song;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final List<Widget> trailing;
  final bool showTime;
  const NoirSongRow(
      {super.key, required this.song, required this.onTap, this.onLongPress, this.trailing = const [], this.showTime = true});

  @override
  Widget build(BuildContext context) => NoirPlayingBuilder(
        builder: (context, id, _) => NoirRow(
          leading: NoirCover(path: song.artPath, seed: song.id, size: 46, radius: 9),
          title: song.title,
          subtitle: song.artist,
          time: showTime && song.duration > 0 ? noirClock(Duration(seconds: song.duration)) : null,
          active: id == song.id,
          dimmed: song.missing,
          trailing: trailing,
          onTap: onTap,
          onLongPress: onLongPress,
        ),
      );
}

/// El id de lo que suena y si está sonando.
class NoirPlayingBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, String? id, bool playing) builder;
  const NoirPlayingBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    final handler = context.read<AudioPlayerHandler>();
    return StreamBuilder<MediaItem?>(
      stream: handler.mediaItem,
      initialData: handler.mediaItem.value,
      builder: (context, item) => StreamBuilder<bool>(
        stream: handler.playbackState.map((s) => s.playing).distinct(),
        initialData: handler.playbackState.value.playing,
        builder: (context, playing) => builder(context, item.data?.id, playing.data ?? false),
      ),
    );
  }
}

String noirClock(Duration d) {
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  final m = d.inMinutes % 60;
  return d.inHours > 0 ? '${d.inHours}:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

/// Estado vacío: anillos de disco y un punto de luz.
class NoirEmpty extends StatelessWidget {
  final String title;
  final String body;
  final Widget? action;
  const NoirEmpty({super.key, required this.title, required this.body, this.action});

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ExcludeSemantics(
              child: CustomPaint(size: const Size.square(132), painter: _RingsPainter(AppTheme.primaryLight)),
            ),
            const SizedBox(height: 20),
            Text(title, textAlign: TextAlign.center, style: noirSerif(27, height: 1.1)),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Text(body,
                  textAlign: TextAlign.center, style: noirSans(14, color: NoirColors.soft, height: 1.35)),
            ),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ]),
        ),
      );
}

class _RingsPainter extends CustomPainter {
  final Color accent;
  const _RingsPainter(this.accent);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x1FFFFFFF);
    for (final f in const [1.0, .82, .64, .46, .28]) {
      canvas.drawCircle(c, size.width / 2 * f - 1, line);
    }
    canvas.drawCircle(c, 4.5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.accent != accent;
}

/// Hoja inferior con una lista de acciones.
Future<void> showNoirMenu(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<NoirMenuItem> items,
}) =>
    showNoirSheet(
      context,
      title: title,
      subtitle: subtitle,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items)
            NoirPress(
              key: item.key,
              label: item.label,
              scale: false,
              selected: item.selected,
              onTap: () {
                Navigator.pop(sheet);
                item.onTap();
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Row(children: [
                  NoirIcon(item.glyph,
                      size: 21,
                      color: item.danger
                          ? AppColors.danger
                          : item.selected
                              ? AppTheme.primaryLight
                              : NoirColors.soft),
                  const SizedBox(width: 16),
                  Expanded(
                      child: Text(item.label,
                          style: noirSans(15,
                              color: item.danger
                                  ? AppColors.danger
                                  : item.selected
                                      ? AppTheme.primaryLight
                                      : null))),
                  if (item.badge > 0)
                    Text('${item.badge}', style: noirSans(13, color: AppTheme.primaryLight, weight: FontWeight.w600)),
                ]),
              ),
            ),
        ],
      ),
    );

class NoirMenuItem {
  final NoirGlyph glyph;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  final bool selected;
  final int badge;
  final Key? key;
  const NoirMenuItem(this.glyph, this.label, this.onTap,
      {this.danger = false, this.selected = false, this.badge = 0, this.key});
}

Future<void> showNoirSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required WidgetBuilder builder,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.sheet,
      constraints: const BoxConstraints(maxWidth: 480),
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: NoirColors.line),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: noirSerif(25, height: 1.1)),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(13, color: NoirColors.soft)),
            ],
            const SizedBox(height: 10),
            builder(sheet),
          ]),
        ),
      ),
    );

/// Interruptor de una opción, con su explicación.
class NoirSwitchRow extends StatelessWidget {
  final String label;
  final String? hint;
  final bool value;
  final ValueChanged<bool> onChanged;
  const NoirSwitchRow({super.key, required this.label, this.hint, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: InkWell(
          onTap: () => onChanged(!value),
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(children: [
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: noirSans(15)),
                  if (hint != null) Text(hint!, style: noirSans(12.5, color: NoirColors.soft, height: 1.3)),
                ]),
              ),
              const SizedBox(width: 12),
              Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: AppColors.onPrimary,
                activeTrackColor: AppTheme.primary,
                inactiveThumbColor: NoirColors.soft,
                inactiveTrackColor: const Color(0xFF1C1415),
                trackOutlineColor: const WidgetStatePropertyAll(NoirColors.line),
              ),
            ]),
          ),
        ),
      );
}

/// Fondo de pantalla de Noir.
class NoirGround extends StatelessWidget {
  final Widget child;
  const NoirGround({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ColoredBox(color: NoirColors.ground, child: child);
}
