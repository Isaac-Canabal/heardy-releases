import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../screens/now_playing_screen.dart' show SmartAlbumArt;
import '../skin_page.dart';
import 'sumi_look.dart';
import 'sumi_print.dart';
import 'sumi_strings.dart';

const sumiGutter = 24.0;

TextStyle sumiTitle(double size, Color color, {double height = 1.12}) =>
    TextStyle(fontFamily: sumiDisplayFont, fontSize: size, height: height, color: color, fontWeight: FontWeight.w400);

TextStyle sumiText(double size, Color color, {FontWeight weight = FontWeight.w500, double height = 1.25}) =>
    TextStyle(fontFamily: sumiBodyFont, fontSize: size, height: height, color: color, fontWeight: weight);

const sumiFigures = [FontFeature.tabularFigures()];

bool sumiStill(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// Botón plano que cede un poco al pulsarlo.
class SumiTap extends StatefulWidget {
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;
  final BorderRadius radius;
  final bool sink;
  const SumiTap({
    super.key,
    required this.onTap,
    this.onLongPress,
    required this.child,
    this.radius = const BorderRadius.all(Radius.circular(12)),
    this.sink = true,
  });

  @override
  State<SumiTap> createState() => _SumiTapState();
}

class _SumiTapState extends State<SumiTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final ink = DefaultTextStyle.of(context).style.color ?? sumiInk;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onSecondaryTap: widget.onLongPress,
        borderRadius: widget.radius,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: ink.withValues(alpha: .07),
        focusColor: ink.withValues(alpha: .14),
        onHighlightChanged: widget.sink ? (v) => setState(() => _down = v) : null,
        child: AnimatedScale(
          scale: _down && !sumiStill(context) ? .96 : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Herramienta sin fondo de 48 px. Con [dot] lleva un punto de sello.
class SumiTool extends StatelessWidget {
  final SumiGlyph glyph;
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final double size;
  final Color? dot;
  final bool? selected;
  const SumiTool(
    this.glyph, {
    super.key,
    required this.label,
    required this.onTap,
    required this.color,
    this.size = 24,
    this.dot,
    this.selected,
  });

  @override
  Widget build(BuildContext context) => _Labelled(
        label: label,
        selected: selected,
        enabled: onTap != null,
        child: SumiTap(
          onTap: onTap,
          radius: BorderRadius.circular(24),
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Stack(clipBehavior: Clip.none, children: [
                SumiIcon(glyph, size: size, color: onTap == null ? color.withValues(alpha: .3) : color),
                if (dot != null)
                  Positioned(right: -4, top: -3, child: SumiDot(color: dot!)),
              ]),
            ),
          ),
        ),
      );
}

class _Labelled extends StatelessWidget {
  final String label;
  final bool enabled;
  final bool? selected;
  final Widget child;
  const _Labelled({required this.label, required this.child, this.enabled = true, this.selected});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Semantics(button: true, enabled: enabled, label: label, toggled: selected, child: child),
      );
}

class SumiDot extends StatelessWidget {
  final Color color;
  final double size;
  const SumiDot({super.key, required this.color, this.size = 9});

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: DecoratedBox(decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      );
}

/// Disco de tinta: la acción principal de una pantalla.
class SumiRound extends StatelessWidget {
  final SumiGlyph glyph;
  final String label;
  final VoidCallback? onTap;
  final Color color, onColor;
  final double size;
  final bool busy;
  const SumiRound(
    this.glyph, {
    super.key,
    required this.label,
    required this.onTap,
    required this.color,
    required this.onColor,
    this.size = 60,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) => _Labelled(
        label: label,
        enabled: onTap != null,
        child: SumiTap(
          onTap: onTap,
          radius: BorderRadius.circular(size / 2),
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: onTap == null ? color.withValues(alpha: .35) : color,
              shape: BoxShape.circle,
            ),
            child: busy
                ? SizedBox.square(
                    dimension: size * .4,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: onColor),
                  )
                : SumiIcon(glyph, size: size * .44, color: onColor),
          ),
        ),
      );
}

class SumiButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool filled, busy;
  final Color? ink, paper;
  const SumiButton(this.label, {super.key, required this.onTap, this.filled = false, this.busy = false, this.ink, this.paper});

  @override
  Widget build(BuildContext context) {
    final look = SumiLook.of(context).paper;
    final ink = this.ink ?? look.text, paper = this.paper ?? look.paper;
    final off = onTap == null;
    final front = filled && !off ? paper : (off ? ink.withValues(alpha: .7) : ink);
    return Semantics(
      button: true,
      enabled: !off,
      child: SumiTap(
        onTap: busy ? null : onTap,
        radius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: filled && !off ? ink : null,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: off ? ink.withValues(alpha: .3) : ink, width: 1.5),
          ),
          child: busy
              ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: front))
              : Text(label, textAlign: TextAlign.center, style: sumiText(17, front, weight: FontWeight.w700)),
        ),
      ),
    );
  }
}

/// Pestañas de texto con una pincelada bajo la elegida.
class SumiTabs<T> extends StatelessWidget {
  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;
  final Color color;
  final Key Function(T)? keyOf;
  const SumiTabs({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    required this.color,
    this.keyOf,
  });

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: color, width: 1.5))),
        child: Row(children: [
          for (final (item, label) in items)
            Expanded(
              child: Semantics(
                button: true,
                selected: item == value,
                child: SumiTap(
                  key: keyOf?.call(item),
                  sink: false,
                  onTap: () => onChanged(item),
                  child: CustomPaint(
                    painter: item == value ? _StrokePainter(color) : null,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 46),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sumiText(18, color, weight: item == value ? FontWeight.w700 : FontWeight.w500),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
}

class _StrokePainter extends CustomPainter {
  final Color color;
  _StrokePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final l = size.width * .14, r = size.width * .86, y = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(l, y - 1.6)
        ..lineTo(l + 4, y - 2.8)
        ..lineTo(r - 8, y - 2.2)
        ..lineTo(r, y - 1)
        ..lineTo(r - 3, y + 2.6)
        ..lineTo(l + 10, y + 3.2)
        ..lineTo(l + 1, y + 2.2)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_StrokePainter old) => old.color != color;
}

/// Libro abierto: la lámina a la izquierda y el texto a la derecha. Donde no
/// caben las dos páginas, la lámina queda de cabecera de una sola lista.
class SumiBook extends StatelessWidget {
  static const minWidth = 720.0;
  final Widget Function(BuildContext context, {required bool open}) plate;
  final List<Widget> Function(BuildContext context, {required bool open}) slivers;
  final ScrollController? controller;
  final Color plateColor;

  /// Con `false` la página de la izquierda se desplaza si no cabe.
  final bool platePinned;
  const SumiBook({
    super.key,
    required this.plate,
    required this.slivers,
    required this.plateColor,
    this.controller,
    this.platePinned = true,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final open = box.maxWidth >= minWidth;
        final list = CustomScrollView(
          controller: controller,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            if (!open) SliverToBoxAdapter(child: plate(context, open: false)),
            ...slivers(context, open: open),
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ],
        );
        if (!open) return list;
        final left = plate(context, open: true);
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: (box.maxWidth * .42).clamp(300.0, 470.0),
            child: SumiPaperBox(
              color: plateColor,
              child: platePinned
                  ? left
                  : LayoutBuilder(
                      builder: (context, page) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: page.maxHeight),
                          child: left,
                        ),
                      ),
                    ),
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: list),
            ),
          ),
        ]);
      });
}

/// Cabecera de las páginas sin lámina.
class SumiHead extends StatelessWidget {
  final String title;
  final List<Widget> actions;

  /// `null`: vuelve a Inicio, o cierra la ruta si la página es una ruta.
  final VoidCallback? onBack;
  final Key? backKey;
  const SumiHead(this.title, {super.key, this.actions = const [], this.onBack, this.backKey});

  @override
  Widget build(BuildContext context) {
    final paper = SumiLook.of(context).paper;
    final shell = SkinShellScope.maybeOf(context);
    final canPop = Navigator.of(context).canPop();
    final showBack = onBack != null || canPop || !(shell?.isDesktop ?? false);
    return Padding(
      padding: EdgeInsets.fromLTRB(showBack ? 8 : sumiGutter, 10, 10, 6),
      child: Row(children: [
        if (showBack)
          SumiTool(
            SumiGlyph.atras,
            key: backKey,
            label: AppLocalizations.of(context)!.commonBack,
            color: paper.text,
            onTap: onBack ??
                () => canPop ? Navigator.of(context).maybePop() : shell?.selectPage(SkinPage.home),
          ),
        const SizedBox(width: 4),
        Expanded(
          child: Semantics(
            header: true,
            // Una sola palabra se encoge antes que partirse.
            child: title.contains(' ')
                ? Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1),
                    style: sumiTitle(26, paper.text))
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(title, style: sumiTitle(26, paper.text)),
                  ),
          ),
        ),
        ...actions,
      ]),
    );
  }
}

class SumiSection extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final EdgeInsets padding;
  const SumiSection(this.title, {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(24, 26, 12, 6)});

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: sumiTitle(22, SumiLook.of(context).paper.text)),
            ),
          ),
          ?trailing,
        ]),
      );
}

/// Fila de canción: título, artista y duración; el sello marca la que suena.
class SumiSongRow extends StatelessWidget {
  final String title, artist;
  final String? time;
  final bool current;
  final VoidCallback? onTap;
  final VoidCallback? onMore;
  final Widget? leading, trailing;

  /// Con las carátulas encendidas, la de esta canción.
  final ({String path, String? url})? cover;
  final bool dimmed;
  const SumiSongRow({
    super.key,
    required this.title,
    required this.artist,
    this.time,
    this.current = false,
    this.onTap,
    this.onMore,
    this.leading,
    this.trailing,
    this.cover,
    this.dimmed = false,
  });

  @override
  Widget build(BuildContext context) {
    final look = SumiLook.of(context);
    final paper = look.paper;
    return Semantics(
      selected: current,
      child: SumiTap(
        sink: false,
        onTap: onTap,
        onLongPress: onMore,
        child: Container(
          constraints: const BoxConstraints(minHeight: 62),
          padding: EdgeInsets.fromLTRB(12, 8, onMore == null && trailing == null ? 12 : 0, 8),
          child: Row(children: [
            if (current) ...[SumiDot(color: paper.seal), const SizedBox(width: 10)],
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            if (look.covers && cover != null) ...[
              SmartAlbumArt(artPath: cover!.path, artUrl: cover!.url, title: title, size: 44),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: sumiText(19, dimmed ? paper.text2 : paper.text,
                      weight: current ? FontWeight.w700 : FontWeight.w500, height: 1.2),
                ),
                Text(artist,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: sumiText(15, paper.text2, height: 1.35)),
              ]),
            ),
            if (time != null) ...[
              const SizedBox(width: 10),
              Text(time!, style: sumiText(15, paper.text2).copyWith(fontFeatures: sumiFigures)),
            ],
            ?trailing,
            if (onMore != null)
              SumiTool(
                SumiGlyph.mas,
                label: SumiStrings.moreFor.of(context, {'name': title}),
                color: paper.text2,
                size: 20,
                onTap: onMore,
              ),
          ]),
        ),
      ),
    );
  }
}

String sumiTime(int seconds) {
  final s = seconds < 0 ? 0 : seconds, two = (s % 60).toString().padLeft(2, '0');
  final m = s ~/ 60;
  return m < 60 ? '$m:$two' : '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}:$two';
}

/// «3 h 20 min»; corto y sin segundos.
String sumiSpan(int seconds) {
  final m = (seconds / 60).round();
  if (m < 60) return '$m min';
  return m % 60 == 0 ? '${m ~/ 60} h' : '${m ~/ 60} h ${m % 60} min';
}

/// Lámina vacía: el farol y una frase.
class SumiEmpty extends StatelessWidget {
  final String title;
  final String? body;
  final Widget? action;
  final Color? ink;
  final SumiEarth earth;
  const SumiEmpty({
    super.key,
    required this.title,
    this.body,
    this.action,
    this.ink,
    this.earth = SumiEarth.arena,
  });

  @override
  Widget build(BuildContext context) {
    final look = SumiLook.of(context);
    final color = ink ?? look.paper.text;
    return Padding(
      padding: const EdgeInsets.fromLTRB(sumiGutter, 12, sumiGutter, 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          height: 220,
          constraints: const BoxConstraints(maxWidth: 300),
          clipBehavior: ink == null ? Clip.antiAlias : Clip.none,
          decoration: ink == null
              ? BoxDecoration(color: look.paper.of(earth).field, borderRadius: BorderRadius.circular(14))
              : null,
          child: SumiPrint(print: 'vacio', earth: earth, look: look, inset: const EdgeInsets.only(top: 6, bottom: -14)),
        ),
        const SizedBox(height: 18),
        Text(title, textAlign: TextAlign.center, style: sumiTitle(22, color)),
        if (body != null) ...[
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(body!,
                textAlign: TextAlign.center, style: sumiText(17, ink ?? look.paper.text2, height: 1.35)),
          ),
        ],
        if (action != null) ...[const SizedBox(height: 18), action!],
      ]),
    );
  }
}

class SumiLoading extends StatelessWidget {
  const SumiLoading({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2.5, color: SumiLook.of(context).paper.text)),
      );
}

/// Campo de texto con una línea de tinta debajo.
class SumiField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final Key? fieldKey;
  final ValueChanged<String>? onChanged, onSubmitted;
  final Widget? trailing;
  final bool autofocus;
  final Color? ink;
  final TextInputType? keyboardType;
  const SumiField({
    super.key,
    required this.controller,
    required this.hint,
    this.fieldKey,
    this.onChanged,
    this.onSubmitted,
    this.trailing,
    this.autofocus = false,
    this.ink,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    final paper = SumiLook.of(context).paper;
    final color = ink ?? paper.text;
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: color, width: 2))),
      child: Row(children: [
        SumiIcon(SumiGlyph.lupa, color: color, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            key: fieldKey,
            controller: controller,
            autofocus: autofocus,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            keyboardType: keyboardType,
            textInputAction: TextInputAction.search,
            cursorColor: ink ?? paper.seal,
            style: sumiText(20, color),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: sumiText(20, ink ?? paper.text2),
              hintMaxLines: 1,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        ?trailing,
      ]),
    );
  }
}

/// Renglón de ajuste o de índice.
class SumiLine extends StatelessWidget {
  final String label;
  final String? note;
  final SumiGlyph? glyph;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? color;
  const SumiLine(this.label, {super.key, this.note, this.glyph, this.trailing, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    final paper = SumiLook.of(context).paper;
    return SumiTap(
      sink: false,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          if (glyph != null) ...[SumiIcon(glyph!, color: color ?? paper.text, size: 22), const SizedBox(width: 16)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: sumiText(18, color ?? paper.text)),
              if (note != null) Text(note!, style: sumiText(15, paper.text2)),
            ]),
          ),
          ?trailing,
        ]),
      ),
    );
  }
}

class SumiSwitch extends StatelessWidget {
  final String label;
  final String? note;
  final bool value;
  final ValueChanged<bool> onChanged;
  const SumiSwitch(this.label, {super.key, this.note, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          toggled: value,
          child: SumiLine(
            label,
            note: note,
            onTap: () => onChanged(!value),
            trailing: ExcludeSemantics(child: _Knob(value)),
          ),
        ),
      );
}

class _Knob extends StatelessWidget {
  final bool on;
  const _Knob(this.on);
  @override
  Widget build(BuildContext context) {
    final paper = SumiLook.of(context).paper;
    return AnimatedContainer(
      duration: sumiStill(context) ? Duration.zero : const Duration(milliseconds: 180),
      width: 50,
      height: 28,
      padding: const EdgeInsets.all(4),
      alignment: on ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: on ? paper.text : null,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: paper.text, width: 1.5),
      ),
      child: SumiDot(color: on ? paper.paper : paper.text, size: 17),
    );
  }
}

Future<T?> showSumiSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) {
  final paper = SumiLook.read(context).paper;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: paper.paper,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (sheet) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * .84),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 12, 4),
            child: Row(children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: sumiTitle(24, paper.text)),
                ),
              ),
              SumiTool(SumiGlyph.cerrar,
                  label: MaterialLocalizations.of(context).closeButtonTooltip, color: paper.text, onTap: () => Navigator.pop(sheet)),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              child: DefaultTextStyle.merge(style: TextStyle(color: paper.text), child: Builder(builder: builder)),
            ),
          ),
        ]),
      ),
    ),
  );
}
