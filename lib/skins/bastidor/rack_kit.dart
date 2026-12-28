import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'rack_look.dart';

/// Una pieza atornillada: chapa, hueco oscuro o rótulo.
enum RackSheet { plate, well, label }

class RackPanel extends StatelessWidget {
  final RackSheet sheet;
  final EdgeInsetsGeometry padding;
  final Widget? child;

  const RackPanel({super.key, this.sheet = RackSheet.plate, this.padding = EdgeInsets.zero, this.child});

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final p = look.paint;
    final color = switch (sheet) {
      RackSheet.plate => p.plate,
      RackSheet.well => p.well,
      RackSheet.label => p.label,
    };
    return CustomPaint(
      painter: _SheetPainter(sheet, color, p.light, p.line, look.radius, flat: look.joined),
      child: Material(type: MaterialType.transparency, child: Padding(padding: padding, child: child)),
    );
  }
}

class _SheetPainter extends CustomPainter {
  final RackSheet sheet;
  final Color color, light, line;
  final double radius;
  final bool flat;
  const _SheetPainter(this.sheet, this.color, this.light, this.line, this.radius, {required this.flat});

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    canvas.drawRRect(r, Paint()..color = color);
    if (flat || sheet == RackSheet.label) return;
    canvas.save();
    canvas.clipRRect(r);
    if (sheet == RackSheet.well) {
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 3), Paint()..color = const Color(0x38000000));
      canvas.drawRect(Rect.fromLTWH(0, size.height - 1, size.width, 1), Paint()..color = light.withValues(alpha: .5));
    } else {
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 1), Paint()..color = light);
      canvas.drawRect(Rect.fromLTWH(0, size.height - 1, size.width, 1), Paint()..color = line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SheetPainter old) =>
      old.color != color || old.radius != radius || old.sheet != sheet || old.line != line || old.flat != flat;
}

/// Una tecla. En relieve se hunde al pulsarla y se queda hundida si [on].
class RackKey extends StatefulWidget {
  final IconData? icon;
  final String? label;

  /// Nombre para el lector de pantalla y el globo; por defecto, [label].
  final String? tooltip;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;

  /// La tecla de acción principal, en el color de señal.
  final bool primary;

  /// Encendida: queda oscura y, en relieve, hundida. null si no es un interruptor.
  final bool? on;
  final double iconSize;
  final double height;
  final bool vertical;
  final EdgeInsets padding;

  /// Sobre un hueco oscuro.
  final bool onWell;

  /// Sustituye al icono (una rueda de espera, un número…).
  final Widget? face;

  const RackKey({
    super.key,
    this.icon,
    this.label,
    this.tooltip,
    required this.onPressed,
    this.onLongPress,
    this.primary = false,
    this.on,
    this.iconSize = 22,
    this.height = 46,
    this.vertical = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 10),
    this.onWell = false,
    this.face,
  });

  @override
  State<RackKey> createState() => _RackKeyState();
}

class _RackKeyState extends State<RackKey> {
  bool _down = false, _hover = false, _focus = false;

  void _set({bool? down, bool? hover, bool? focus}) => setState(() {
        _down = down ?? _down;
        _hover = hover ?? _hover;
        _focus = focus ?? _focus;
      });

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final p = look.paint;
    final enabled = widget.onPressed != null;
    final on = widget.on ?? false;
    final solid = look.keys == RackKeys.solid;
    final flat = look.keys == RackKeys.flat;

    final baseInk = widget.onWell ? p.wellInk : p.ink;
    var fill = widget.primary ? p.signal : p.key;
    var ink = widget.primary ? p.onSignal : p.keyInk;
    var lip = widget.primary ? p.signalLip : p.keyLip;
    if (on) {
      (fill, ink, lip) = widget.onWell ? (p.lamp, p.well, p.well) : (p.ink, p.plate, p.ink);
    } else if (flat && !widget.primary) {
      (fill, ink) = (Colors.transparent, baseInk);
    }
    if (_hover && enabled) {
      fill = fill.a == 0 ? baseInk.withValues(alpha: .1) : Color.lerp(fill, ink, .08)!;
    }
    final pressed = _down || on;
    final lipHeight = solid ? 4.0 : 0.0;
    final radius = look.keys == RackKeys.round ? widget.height / 2 : 3.0;

    final icon = widget.face ?? (widget.icon == null ? null : Icon(widget.icon, size: widget.iconSize, color: ink));
    final text = widget.label == null
        ? null
        : Text(
            widget.label!,
            maxLines: widget.vertical ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: RackType.label(ink, size: widget.vertical ? 11.5 : 14),
          );
    final content = icon == null || text == null
        ? icon ?? text ?? const SizedBox.shrink()
        : widget.vertical
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [Flexible(flex: 0, child: icon), const SizedBox(height: 2), Flexible(child: text)])
            : Row(mainAxisSize: MainAxisSize.min, children: [
                icon,
                const SizedBox(width: 8),
                Flexible(child: text),
              ]);

    final key = MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        toggled: widget.on,
        label: widget.tooltip != null && widget.label != widget.tooltip ? widget.tooltip : null,
        child: Opacity(
          opacity: enabled ? 1 : .45,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onPressed,
              onLongPress: widget.onLongPress,
              onHighlightChanged: (v) => _set(down: v),
              onHover: (v) => _set(hover: v),
              onFocusChange: (v) => _set(focus: v),
              splashFactory: NoSplash.splashFactory,
              hoverColor: Colors.transparent,
              highlightColor: Colors.transparent,
              focusColor: Colors.transparent,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: widget.height, minWidth: 44),
                child: CustomPaint(
                  painter: _KeyPainter(
                    fill: fill,
                    lip: lip,
                    outline: flat && !widget.primary ? baseInk.withValues(alpha: .55) : null,
                    lipHeight: lipHeight,
                    pressed: pressed,
                    radius: radius,
                    focus: _focus ? (widget.onWell ? p.lamp : p.focus) : null,
                  ),
                  child: Padding(
                    padding: widget.padding.add(EdgeInsets.only(
                      top: 3 + (pressed ? lipHeight * .75 : 0),
                      bottom: 3 + (pressed ? lipHeight * .25 : lipHeight),
                    )),
                    child: Center(widthFactor: 1, heightFactor: 1, child: widget.label == null ? FittedBox(fit: BoxFit.scaleDown, child: content) : content),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final tip = widget.tooltip ?? (widget.label == null ? null : '');
    return tip == null || tip.isEmpty
        ? key
        : Tooltip(message: tip, excludeFromSemantics: true, child: key);
  }
}

class _KeyPainter extends CustomPainter {
  final Color fill, lip;
  final Color? outline, focus;
  final double lipHeight, radius;
  final bool pressed;
  const _KeyPainter({
    required this.fill,
    required this.lip,
    required this.outline,
    required this.lipHeight,
    required this.pressed,
    required this.radius,
    required this.focus,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(radius);
    if (lipHeight > 0) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(0, lipHeight, size.width, size.height - lipHeight), r),
          Paint()..color = lip);
    }
    final top = pressed ? lipHeight * .75 : 0.0;
    final face = RRect.fromRectAndRadius(Rect.fromLTWH(0, top, size.width, size.height - lipHeight), r);
    canvas.drawRRect(face, Paint()..color = fill);
    if (lipHeight > 0 && !pressed) {
      canvas.drawLine(Offset(radius, .5), Offset(size.width - radius, .5),
          Paint()..color = const Color(0x55FFFFFF));
    }
    if (outline != null) {
      canvas.drawRRect(
          face.deflate(.75),
          Paint()
            ..color = outline!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
    }
    if (focus != null) {
      canvas.drawRRect(
          face.deflate(3),
          Paint()
            ..color = focus!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(_KeyPainter old) =>
      old.fill != fill ||
      old.lip != lip ||
      old.outline != outline ||
      old.lipHeight != lipHeight ||
      old.pressed != pressed ||
      old.radius != radius ||
      old.focus != focus;
}

/// Varias teclas de las que sólo una está hundida.
class RackChoice<T> extends StatelessWidget {
  final List<(T, String)> items;
  final T selected;
  final ValueChanged<T> onSelected;
  final Key Function(T value)? keyOf;
  final double height;

  const RackChoice({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.keyOf,
    this.height = 44,
  });

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, (value, label)) in items.indexed) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: RackKey(
              key: keyOf?.call(value),
              label: label,
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              on: value == selected,
              onPressed: () => onSelected(value),
            ),
          ),
        ],
      ]);
}

/// El campo de texto hundido en la chapa.
class RackField extends StatelessWidget {
  final Key? fieldKey;
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final ValueChanged<String>? onChanged, onSubmitted;
  final bool autofocus;
  final TextInputType? keyboardType;
  final String clearTooltip;

  const RackField({
    super.key,
    this.fieldKey,
    required this.controller,
    required this.hint,
    this.icon = Icons.search_sharp,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.keyboardType,
    required this.clearTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    OutlineInputBorder border(Color c, double w) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(3), borderSide: BorderSide(color: c, width: w));
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => TextField(
        key: fieldKey,
        controller: controller,
        autofocus: autofocus,
        keyboardType: keyboardType,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        cursorColor: p.lamp,
        style: RackType.body(p.wellInk, size: 15),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: p.well,
          hoverColor: p.well,
          hintText: hint,
          hintStyle: RackType.body(p.wellInk2, size: 15),
          prefixIcon: Icon(icon, color: p.wellInk2, size: 20),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: clearTooltip,
                  icon: Icon(Icons.close_sharp, color: p.wellInk, size: 20),
                  onPressed: () {
                    controller.clear();
                    onChanged?.call('');
                  },
                ),
          contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          enabledBorder: border(p.line, 1),
          focusedBorder: border(p.lamp, 2),
          border: border(p.line, 1),
        ),
      ),
    );
  }
}

/// Carátula cuadrada, o la inicial sobre una chapa si no hay imagen.
class RackCover extends StatelessWidget {
  final String? path;
  final String? url;
  final String title;
  final double? size;

  const RackCover({super.key, this.path, this.url, required this.title, this.size});

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    final fallback = CoverFallback(title: title);
    final cache = size == null ? null : (size! * MediaQuery.devicePixelRatioOf(context)).round();
    final Widget image;
    if (path != null && path!.isNotEmpty) {
      image = Image.file(File(path!), fit: BoxFit.cover, cacheWidth: cache, gaplessPlayback: true, errorBuilder: (_, __, ___) => fallback);
    } else if (url != null && url!.isNotEmpty) {
      image = Image.network(url!, fit: BoxFit.cover, cacheWidth: cache, gaplessPlayback: true, errorBuilder: (_, __, ___) => fallback);
    } else {
      image = fallback;
    }
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: ColoredBox(color: p.well, child: image),
      ),
    );
  }
}

/// Canción sin carátula: rayas de color sacadas de su título, siempre las mismas.
class CoverFallback extends StatelessWidget {
  final String title;
  const CoverFallback({super.key, required this.title});

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _FallbackPainter(spineHue(title)),
        child: LayoutBuilder(builder: (context, box) {
          final side = math.min(box.maxWidth, box.maxHeight);
          final text = title.trim();
          return Center(
            child: Text(
              text.isEmpty ? '♪' : text.characters.first.toUpperCase(),
              textScaler: TextScaler.noScaling,
              style: RackType.title(const Color(0xFFF6F3E6), size: side.isFinite ? math.max(12, side * .42) : 24),
            ),
          );
        }),
      );
}

class _FallbackPainter extends CustomPainter {
  final double hue;
  const _FallbackPainter(this.hue);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = HSLColor.fromAHSL(1, hue, .38, .3).toColor());
    canvas.drawRect(Rect.fromLTWH(0, size.height * .78, size.width, size.height * .22),
        Paint()..color = HSLColor.fromAHSL(1, (hue + 40) % 360, .5, .46).toColor());
    canvas.drawRect(Rect.fromLTWH(0, size.height * .7, size.width, size.height * .05),
        Paint()..color = HSLColor.fromAHSL(1, (hue + 200) % 360, .4, .6).toColor());
  }

  @override
  bool shouldRepaint(_FallbackPainter old) => old.hue != hue;
}

/// Un tono estable para un título (no depende de `hashCode`).
double spineHue(String title) {
  var h = 0;
  for (final c in title.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return (h % 360).toDouble();
}

/// La cabecera de una pantalla: título y teclas a la derecha.
class RackHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;

  const RackHeader({super.key, required this.title, this.subtitle, this.leading, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(look.margin, 10, look.margin, 8),
      child: Row(children: [
        if (leading != null) ...[leading!, const SizedBox(width: 10)],
        Expanded(
          child: Semantics(
            header: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RackType.title(look.paint.ink, size: 28)),
              if (subtitle != null)
                Text(subtitle!,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.body(look.paint.ink2, size: 13)),
            ]),
          ),
        ),
        for (final a in actions) ...[const SizedBox(width: 6), a],
      ]),
    );
  }
}

/// Un mensaje de pantalla vacía sobre una chapa.
class RackNotice extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? body;
  final List<Widget> actions;

  const RackNotice({super.key, required this.icon, required this.title, this.body, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final p = look.paint;
    return RackPanel(
      padding: const EdgeInsets.all(20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 30, color: p.ink2),
        const SizedBox(height: 12),
        Text(title, style: RackType.title(p.ink, size: 22)),
        if (body != null) ...[
          const SizedBox(height: 6),
          Text(body!, style: RackType.body(p.ink2, size: 15)),
        ],
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ]),
    );
  }
}

/// Abre el menú de una tecla justo debajo de ella.
Future<T?> showRackMenu<T>(BuildContext context, List<(T, IconData, String)> items, {T? selected}) {
  final p = RackLook.paintNow(context);
  final box = context.findRenderObject()! as RenderBox;
  final overlay = Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
  final at = box.localToGlobal(Offset(0, box.size.height), ancestor: overlay);
  return showMenu<T>(
    context: context,
    color: p.plate,
    position: RelativeRect.fromLTRB(at.dx, at.dy, overlay.size.width - at.dx - box.size.width, 0),
    items: [
      for (final (value, icon, label) in items)
        PopupMenuItem(
          value: value,
          child: Row(children: [
            Icon(icon, size: 20, color: p.ink),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: RackType.body(p.ink, size: 15))),
            if (value == selected && selected != null) Icon(Icons.check_sharp, size: 20, color: p.accentText),
          ]),
        ),
    ],
  );
}
