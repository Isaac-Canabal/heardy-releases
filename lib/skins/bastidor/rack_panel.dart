import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/guide.dart';
import '../../providers/music_provider.dart';
import '../../providers/skin_provider.dart';
import '../../widgets/guide_target.dart';
import '../skin_options.dart';
import '../skin_page.dart';
import '../skin_strings.dart';
import 'bastidor_strings.dart';
import 'rack_kit.dart';
import 'rack_layout.dart';
import 'rack_look.dart';
import 'rack_modules.dart';

/// Si se está montando el panel. Lo comparten la pantalla, el armazón (que
/// esconde el selector para dejar sitio) y las opciones del tema.
final ValueNotifier<bool> rackEditing = ValueNotifier(false);

SkinText bankName(RackBank bank) => switch (bank) {
      RackBank.diario => BastidorStrings.bankDiario,
      RackBank.letra => BastidorStrings.bankLetra,
      RackBank.estudio => BastidorStrings.bankEstudio,
      RackBank.calma => BastidorStrings.bankCalma,
    };

String bankOptionKey(int columns) => 'bank$columns';

RackBank bankOf(SkinOptions options, int columns) =>
    options.choice(bankOptionKey(columns), RackBank.values, or: RackBank.diario);

RackLayout rackOf(SkinOptions options, int columns) =>
    rackFor(options.object(rackOptionKey(columns)), bankOf(options, columns), columns);

Future<void> saveRack(SkinProvider skins, RackBank bank, RackLayout? layout, int columns) {
  final key = rackOptionKey(columns);
  final all = Map<String, Object?>.of(skins.options.object(key))..remove(bank.name);
  if (layout != null) all[bank.name] = layout.toJson();
  return skins.setOption(key, all.isEmpty ? null : all);
}

String moduleName(BuildContext context, String id) {
  final piece = RackSlot.pieceOf(id)!;
  if (piece != RackPiece.folder) return pieceInfo(piece).name.of(context);
  final playlistId = RackSlot(id, 0, 2, 2).playlistId;
  final playlist = context.read<MusicProvider>().playlists.where((p) => p.id == playlistId).firstOrNull;
  return playlist?.name ?? BastidorStrings.folder.of(context);
}

/// El panel entero: bancos, rejilla y, al montar, la bandeja de herramientas.
class RackPanelView extends StatefulWidget {
  final int columns;

  /// Botones añadidos a la cabecera (el armazón de escritorio pone los suyos).
  final List<Widget> actions;
  final Widget? leading;
  const RackPanelView({super.key, required this.columns, this.actions = const [], this.leading});

  @override
  State<RackPanelView> createState() => _RackPanelViewState();
}

class _RackPanelViewState extends State<RackPanelView> {
  final _scroll = ScrollController();
  final _focus = FocusNode(debugLabel: 'Panel de Bastidor');
  final _undo = <RackLayout>[];
  String? _selected;

  /// Mientras se arrastra: cómo quedaría, y dónde está el módulo en píxeles.
  RackLayout? _dragBase, _preview;
  Offset _dragStart = Offset.zero, _dragBy = Offset.zero;
  bool _resizing = false;

  @override
  void initState() {
    super.initState();
    rackEditing.addListener(_onEditing);
    HardwareKeyboard.instance.addHandler(_onDigit);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onDigit);
    rackEditing.removeListener(_onEditing);
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  static final _digits = {
    for (final (i, keys) in [
      (LogicalKeyboardKey.digit1, LogicalKeyboardKey.numpad1),
      (LogicalKeyboardKey.digit2, LogicalKeyboardKey.numpad2),
      (LogicalKeyboardKey.digit3, LogicalKeyboardKey.numpad3),
      (LogicalKeyboardKey.digit4, LogicalKeyboardKey.numpad4),
    ].indexed) ...{keys.$1: RackBank.values[i], keys.$2: RackBank.values[i]},
  };

  /// Del 1 al 4 cambian de panel desde cualquier sitio, salvo al escribir o con
  /// algo abierto encima.
  bool _onDigit(KeyEvent event) {
    final bank = _digits[event.logicalKey];
    if (bank == null || event is! KeyDownEvent || !mounted || !TickerMode.valuesOf(context).enabled) return false;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isMetaPressed || keyboard.isShiftPressed) {
      return false;
    }
    final writing = FocusManager.instance.primaryFocus?.context?.findAncestorStateOfType<EditableTextState>() != null;
    if (writing || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    _setBank(bank);
    return true;
  }

  void _setBank(RackBank bank) {
    setState(() {
      _undo.clear();
      _selected = null;
      _endDrag();
    });
    _skins.setOption(bankOptionKey(widget.columns), bank);
  }

  void _onEditing() {
    if (!mounted) return;
    setState(() {
      _undo.clear();
      _selected = null;
      _endDrag();
    });
    if (rackEditing.value) _focus.requestFocus();
  }

  void _endDrag() {
    _dragBase = _preview = null;
    _dragBy = Offset.zero;
  }

  SkinProvider get _skins => context.read<SkinProvider>();
  RackLayout get _layout => rackOf(_skins.options, widget.columns);
  RackBank get _bank => bankOf(_skins.options, widget.columns);

  void _commit(RackLayout? next) {
    final now = _layout;
    if (next == null || next == now) return;
    _undo.add(now);
    if (_undo.length > 40) _undo.removeAt(0);
    saveRack(_skins, _bank, next, widget.columns);
    setState(() {});
  }

  void _undoLast() {
    if (_undo.isEmpty) return;
    final last = _undo.removeLast();
    saveRack(_skins, _bank, last == factoryRack(_bank, widget.columns) ? null : last, widget.columns);
    setState(() {
      if (_selected != null && !last.contains(_selected!)) _selected = null;
    });
  }

  void _select(String? id) {
    if (_selected != id) setState(() => _selected = id);
    _focus.requestFocus();
  }

  void _step(RackStep step) {
    final id = _selected;
    if (id != null) _commit(_layout.step(id, step));
  }

  void _resizeBy(int dw, int dh) {
    final id = _selected, layout = _layout;
    final slot = id == null ? null : layout[id];
    if (slot != null) _commit(layout.resize(id!, slot.w + dw, slot.h + dh));
  }

  void _remove() {
    final id = _selected;
    if (id == null) return;
    _commit(_layout.remove(id));
    setState(() => _selected = null);
  }

  Future<void> _swap() async {
    final old = _selected;
    if (old == null) return;
    final id = await showModulePicker(context, _layout, widget.columns, title: BastidorStrings.swapModule);
    if (id == null || !mounted) return;
    _commit(_layout.swap(old, id));
    _select(id);
  }

  Future<void> _addModule({RackRect? blank}) async {
    final id = await showModulePicker(context, _layout, widget.columns);
    if (id == null || !mounted) return;
    _commit(_layout.add(id, blank: blank));
    _select(id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients || blank != null) return;
      _scroll.animateTo(_scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!rackEditing.value || event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final arrow = switch (key) {
      LogicalKeyboardKey.arrowLeft => RackStep.left,
      LogicalKeyboardKey.arrowRight => RackStep.right,
      LogicalKeyboardKey.arrowUp => RackStep.up,
      LogicalKeyboardKey.arrowDown => RackStep.down,
      _ => null,
    };
    if (arrow != null) {
      if (_selected == null) {
        final slots = _layout.slots;
        if (slots.isNotEmpty) _select(slots.first.id);
      } else if (shift) {
        switch (arrow) {
          case RackStep.left:
            _resizeBy(-1, 0);
          case RackStep.right:
            _resizeBy(1, 0);
          case RackStep.up:
            _resizeBy(0, -1);
          case RackStep.down:
            _resizeBy(0, 1);
        }
      } else {
        _step(arrow);
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete || key == LogicalKeyboardKey.backspace) {
      _remove();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyZ && HardwareKeyboard.instance.isControlPressed) {
      _undoLast();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      rackEditing.value = false;
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final options = context.watch<SkinProvider?>()?.options ?? const SkinOptions();
    final editing = rackEditing.value;
    final bank = bankOf(options, widget.columns);
    final layout = _preview ?? rackOf(options, widget.columns);
    if (_selected != null && !layout.contains(_selected!)) _selected = null;
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        editing ? _editHeader(look, bank) : _header(look, bank),
        Expanded(
          child: layout.slots.isEmpty
              ? SingleChildScrollView(
                  padding: EdgeInsets.all(look.margin),
                  child: RackNotice(
                    icon: Icons.dashboard_customize_sharp,
                    title: BastidorStrings.emptyPanel.of(context),
                    body: BastidorStrings.emptyPanelBody.of(context),
                    actions: [
                      RackKey(
                        icon: Icons.add_sharp,
                        label: BastidorStrings.addModule.of(context),
                        primary: true,
                        onPressed: () {
                          rackEditing.value = true;
                          _addModule();
                        },
                      ),
                    ],
                  ),
                )
              : GuideTarget(GuideTargetId.skin4, child: _grid(look, layout, editing)),
        ),
        if (editing) _tray(look, layout),
      ]),
    );
  }

  Widget _header(RackLook look, RackBank bank) => Padding(
        padding: EdgeInsets.fromLTRB(look.margin, 8, look.margin, look.gap + 2),
        child: Row(children: [
          if (widget.leading != null) ...[widget.leading!, const SizedBox(width: 6)],
          Expanded(
            child: GuideTarget(
              GuideTargetId.skin3,
              // Cuatro nombres en una fila estrecha: crecen sólo hasta donde caben.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.15,
                child: RackChoice<RackBank>(
                  items: [for (final b in RackBank.values) (b, '${b.index + 1}\n${bankName(b).of(context)}')],
                  selected: bank,
                  keyOf: (b) => Key('bastidor_bank_${b.name}'),
                  onSelected: _setBank,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          GuideTarget(
            GuideTargetId.skin5,
            child: RackKey(
              key: const Key('bastidor_edit'),
              icon: Icons.build_sharp,
              tooltip: BastidorStrings.editTip.of(context),
              height: 44,
              onPressed: () => rackEditing.value = true,
            ),
          ),
          for (final a in widget.actions) ...[const SizedBox(width: 6), a],
        ]),
      );

  Widget _editHeader(RackLook look, RackBank bank) => Padding(
        padding: EdgeInsets.fromLTRB(look.margin, 8, look.margin, look.gap + 2),
        child: Row(children: [
          Expanded(
            child: Text(
              BastidorStrings.editTitle.of(context, {'bank': bankName(bank).of(context)}),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RackType.title(look.paint.ink, size: 24),
            ),
          ),
          if (_layout != factoryRack(bank, widget.columns)) ...[
            RackKey(
              key: const Key('bastidor_factory'),
              icon: Icons.restart_alt_sharp,
              tooltip: BastidorStrings.factory.of(context),
              height: 44,
              onPressed: () => _commit(factoryRack(bank, widget.columns)),
            ),
            const SizedBox(width: 6),
          ],
          RackKey(
            key: const Key('bastidor_undo'),
            icon: Icons.undo_sharp,
            tooltip: BastidorStrings.undo.of(context),
            height: 44,
            onPressed: _undo.isEmpty ? null : _undoLast,
          ),
          const SizedBox(width: 6),
          RackKey(
            key: const Key('bastidor_done'),
            label: BastidorStrings.done.of(context),
            primary: true,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            onPressed: () => rackEditing.value = false,
          ),
        ]),
      );

  // --- Rejilla --------------------------------------------------------------

  Widget _grid(RackLook look, RackLayout layout, bool editing) {
    return LayoutBuilder(builder: (context, box) {
      final gap = look.gap;
      // Las filas crecen con la letra: lo de dentro sigue cabiendo a 130 %.
      final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 1.5);
      final rowH = look.unit * scale + gap;
      final colW = (box.maxWidth - look.margin * 2 + gap) / layout.columns;
      Rect at(RackRect r) => Rect.fromLTWH(r.x * colW, r.y * rowH, r.w * colW - gap, r.h * rowH - gap);
      final still = MediaQuery.disableAnimationsOf(context);
      final move = Duration(milliseconds: still || !editing ? 0 : 170);
      final height = layout.rows * rowH - gap;

      Widget place(Rect r, {required Key key, required Widget child, bool follow = false}) => AnimatedPositioned(
            key: key,
            duration: follow ? Duration.zero : move,
            curve: Curves.easeOutCubic,
            left: r.left,
            top: r.top,
            width: r.width,
            height: r.height,
            child: child,
          );

      final order = [...layout.slots]..sort((a, b) => (a.id == _selected ? 1 : 0) - (b.id == _selected ? 1 : 0));
      return Scrollbar(
        controller: _scroll,
        child: SingleChildScrollView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(look.margin, 0, look.margin, look.margin),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: editing ? () => _select(null) : null,
            child: ColoredBox(
              color: look.joined ? look.paint.line : Colors.transparent,
              child: SizedBox(
                height: height,
                child: Stack(clipBehavior: Clip.none, children: [
                  for (final (i, r) in layout.blanks.indexed)
                    place(at(r), key: ValueKey('blank$i'), child: _blank(look, r, editing)),
                  for (final s in order)
                    if (editing && s.id == _selected)
                      place(
                        _heldRect(at, layout, s.id, box.maxWidth - look.margin * 2),
                        key: ValueKey(s.id),
                        follow: _dragBase != null,
                        child: _held(look, s, colW, rowH),
                      )
                    else
                      place(
                        at(layout.rects[s.id]!),
                        key: ValueKey(s.id),
                        child: editing ? _touchable(look, s, colW, rowH) : RackModule(slot: s),
                      ),
                ]),
              ),
            ),
          ),
        ),
      );
    });
  }

  Rect _heldRect(Rect Function(RackRect) at, RackLayout layout, String id, double width) {
    final base = _dragBase;
    if (base == null) return at(layout.rects[id]!);
    final from = at(base.rects[id]!);
    return _resizing
        ? Rect.fromLTWH(from.left, from.top, math.max(60, from.width + _dragBy.dx), math.max(40, from.height + _dragBy.dy))
        : from.shift(Offset(_dragBy.dx.clamp(-from.left, width - from.right), math.max(-from.top, _dragBy.dy)));
  }

  Widget _blank(RackLook look, RackRect r, bool editing) {
    final p = look.paint;
    final plate = CustomPaint(painter: _BlankPainter(p.plate, p.line, p.keyLip, look.radius), size: Size.infinite);
    if (!editing) return ExcludeSemantics(child: plate);
    return Semantics(
      button: true,
      label: BastidorStrings.blank.of(context),
      child: GestureDetector(
        onTap: () => _addModule(blank: r),
        child: Stack(fit: StackFit.expand, children: [
          plate,
          Center(child: Icon(Icons.add_sharp, color: p.ink2, size: 26)),
        ]),
      ),
    );
  }

  /// Un módulo sin elegir: un toque lo elige y el dedo sigue desplazando la
  /// pantalla. Con ratón se puede arrastrar directamente.
  Widget _touchable(RackLook look, RackSlot s, double colW, double rowH) => Semantics(
        button: true,
        label: moduleName(context, s.id),
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                TapGestureRecognizer.new, (r) => r.onTap = () => _select(s.id)),
            PanGestureRecognizer: GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
                () => PanGestureRecognizer(supportedDevices: const {PointerDeviceKind.mouse}),
                (r) => _wirePan(r, s.id, colW, rowH, resize: false)),
          },
          child: AbsorbPointer(child: ExcludeSemantics(child: RackModule(slot: s))),
        ),
      );

  /// El elegido: se queda con el gesto desde el primer contacto.
  Widget _held(RackLook look, RackSlot s, double colW, double rowH) {
    final p = look.paint;
    return Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
      Semantics(
        selected: true,
        label: moduleName(context, s.id),
        child: RawGestureDetector(
          key: Key('bastidor_held_${s.id}'),
          behavior: HitTestBehavior.opaque,
          gestures: {
            EagerPan: GestureRecognizerFactoryWithHandlers<EagerPan>(
                EagerPan.new, (r) => _wirePan(r, s.id, colW, rowH, resize: false)),
          },
          child: MouseRegion(
            cursor: SystemMouseCursors.move,
            child: AbsorbPointer(child: ExcludeSemantics(child: RackModule(slot: s))),
          ),
        ),
      ),
      IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: p.needle == p.signal ? p.signal : p.lamp, width: 3),
            borderRadius: BorderRadius.circular(look.radius),
          ),
        ),
      ),
      Positioned(
        right: 0,
        bottom: 0,
        child: Semantics(
          label: BastidorStrings.resize.of(context),
          child: RawGestureDetector(
            key: const Key('bastidor_resize'),
            behavior: HitTestBehavior.opaque,
            gestures: {
              EagerPan: GestureRecognizerFactoryWithHandlers<EagerPan>(
                  EagerPan.new, (r) => _wirePan(r, s.id, colW, rowH, resize: true)),
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeDownRight,
              child: SizedBox.square(
                dimension: 44,
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: Container(
                    width: 30,
                    height: 30,
                    color: p.needle == p.signal ? p.signal : p.lamp,
                    child: Icon(Icons.south_east_sharp,
                        size: 20, color: p.needle == p.signal ? p.onSignal : p.onLabel),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }

  void _wirePan(PanGestureRecognizer r, String id, double colW, double rowH, {required bool resize}) {
    double scrolled = 0;
    r
      ..dragStartBehavior = DragStartBehavior.down
      ..onStart = (d) {
        _select(id);
        scrolled = _scroll.offset;
        setState(() {
          _dragBase = _preview = _layout;
          _dragStart = d.globalPosition;
          _dragBy = Offset.zero;
          _resizing = resize;
        });
      }
      ..onUpdate = (d) {
        final base = _dragBase;
        if (base == null) return;
        _edgeScroll(d.globalPosition.dy);
        final by = d.globalPosition - _dragStart + Offset(0, _scroll.offset - scrolled);
        final from = base.rects[id]!;
        final RackLayout next;
        if (resize) {
          next = base.resize(id, from.w + (by.dx / colW).round(), from.h + (by.dy / rowH).round()) ?? base;
        } else {
          next = base.moveTo(id, from.x + (by.dx / colW).round(), from.y + by.dy / rowH);
        }
        setState(() {
          _dragBy = by;
          _preview = next;
        });
      }
      ..onEnd = ((_) => _drop())
      ..onCancel = _drop;
  }

  void _drop() {
    final next = _preview;
    if (_dragBase == null) return;
    setState(_endDrag);
    _commit(next);
  }

  /// Cerca del borde, la pantalla acompaña al módulo.
  void _edgeScroll(double y) {
    final box = _scroll.position.context.storageContext.findRenderObject() as RenderBox?;
    if (box == null) return;
    final top = box.localToGlobal(Offset.zero).dy, bottom = top + box.size.height;
    final by = y < top + 40 ? -12.0 : y > bottom - 40 ? 12.0 : 0.0;
    if (by != 0) {
      _scroll.jumpTo((_scroll.offset + by).clamp(0, _scroll.position.maxScrollExtent));
    }
  }

  // --- Bandeja de herramientas ----------------------------------------------

  Widget _tray(RackLook look, RackLayout layout) {
    final p = look.paint;
    final id = _selected;
    final slot = id == null ? null : layout[id];
    Widget small(IconData icon, SkinText tip, VoidCallback? tap, {Key? key}) => Expanded(
          child: RackKey(
            key: key,
            icon: icon,
            tooltip: tip.of(context),
            onWell: true,
            height: 44,
            iconSize: 20,
            padding: EdgeInsets.zero,
            onPressed: tap,
          ),
        );
    VoidCallback? step(RackStep s) => layout.step(id!, s) == null ? null : () => _step(s);
    VoidCallback? size(int dw, int dh) =>
        layout.canResize(id!, dw: dw, dh: dh) ? () => _resizeBy(dw, dh) : null;
    const gap = SizedBox(width: 5);
    return Material(
      color: p.well,
      child: Padding(
        padding: EdgeInsets.fromLTRB(look.margin, 10, look.margin, 10),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(
                slot == null ? BastidorStrings.editHint.of(context) : moduleName(context, slot.id),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: slot == null ? RackType.body(p.wellInk2, size: 14) : RackType.title(p.wellInk, size: 20),
              ),
            ),
            const SizedBox(width: 8),
            if (slot != null) ...[
              RackKey(
                key: const Key('bastidor_swap'),
                icon: Icons.swap_horiz_sharp,
                tooltip: BastidorStrings.swapModule.of(context),
                onWell: true,
                height: 44,
                onPressed: _swap,
              ),
              gap,
              RackKey(
                key: const Key('bastidor_remove'),
                icon: Icons.delete_outline_sharp,
                tooltip: BastidorStrings.removeModule.of(context),
                onWell: true,
                height: 44,
                onPressed: _remove,
              ),
              gap,
            ],
            RackKey(
              key: const Key('bastidor_add_module'),
              icon: Icons.add_sharp,
              label: slot == null ? BastidorStrings.addModule.of(context) : null,
              tooltip: BastidorStrings.addModule.of(context),
              onWell: true,
              height: 44,
              onPressed: _addModule,
            ),
          ]),
          if (slot != null) ...[
            const SizedBox(height: 8),
            Row(children: [
              small(Icons.arrow_back_sharp, BastidorStrings.moveLeft, step(RackStep.left)),
              gap,
              small(Icons.arrow_upward_sharp, BastidorStrings.moveUp, step(RackStep.up)),
              gap,
              small(Icons.arrow_downward_sharp, BastidorStrings.moveDown, step(RackStep.down),
                  key: const Key('bastidor_move_down')),
              gap,
              small(Icons.arrow_forward_sharp, BastidorStrings.moveRight, step(RackStep.right)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              _sizeLabel(BastidorStrings.width, p),
              small(Icons.remove_sharp, BastidorStrings.narrower, size(-1, 0)),
              gap,
              small(Icons.add_sharp, BastidorStrings.wider, size(1, 0)),
              const SizedBox(width: 12),
              _sizeLabel(BastidorStrings.height, p),
              small(Icons.remove_sharp, BastidorStrings.shorter, size(0, -1)),
              gap,
              small(Icons.add_sharp, BastidorStrings.taller, size(0, 1), key: const Key('bastidor_taller')),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _sizeLabel(SkinText text, RackPaint p) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Text(text.of(context), style: RackType.label(p.wellInk2, size: 13)),
      );
}

/// La tapa ciega de un hueco: chapa lisa con sus dos tornillos.
class _BlankPainter extends CustomPainter {
  final Color plate, line, screw;
  final double radius;
  const _BlankPainter(this.plate, this.line, this.screw, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
        Paint()..color = Color.lerp(plate, line, .28)!);
    if (size.width < 30 || size.height < 30) return;
    final paint = Paint()..color = screw.withValues(alpha: .7);
    final slot = Paint()
      ..color = plate
      ..strokeWidth = 1.2;
    for (final c in [const Offset(11, 11), Offset(size.width - 11, size.height - 11)]) {
      canvas.drawCircle(c, 3.4, paint);
      canvas.drawLine(c + const Offset(-2.2, 1.4), c + const Offset(2.2, -1.4), slot);
    }
  }

  @override
  bool shouldRepaint(_BlankPainter old) => old.plate != plate || old.line != line || old.radius != radius;
}

/// Elige una pieza que no esté montada ya. Devuelve su id de módulo.
Future<String?> showModulePicker(BuildContext context, RackLayout layout, int columns,
    {SkinText title = BastidorStrings.addModule}) {
  final p = RackLook.paintNow(context);
  final music = context.read<MusicProvider>();
  final pieces = [
    for (final piece in RackPiece.values)
      if (piece != RackPiece.folder &&
          !layout.contains(piece.name) &&
          // En el teléfono el volumen es el del sistema.
          (piece != RackPiece.volume || columns >= kDesktopColumns))
        piece,
  ];
  final folders = [
    for (final l in music.playlists)
      if (!layout.contains(RackSlot.folderId(l.id))) l,
  ];
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: p.plate,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(6))),
    builder: (context) {
      Widget row(IconData icon, String title, String? body, String id) => Semantics(
            button: true,
            child: InkWell(
              key: Key('bastidor_pick_$id'),
              onTap: () => Navigator.of(context).pop(id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(children: [
                  Container(
                      width: 40, height: 40, color: p.well, child: Icon(icon, color: p.lamp, size: 22)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.row(p.ink, size: 17)),
                      if (body != null) Text(body, style: RackType.body(p.ink2, size: 13)),
                    ]),
                  ),
                ]),
              ),
            ),
          );
      Widget heading(SkinText text) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Text(text.of(context), style: RackType.title(p.ink, size: 22)),
          );
      final entries = <Widget Function(BuildContext)>[
        (context) => heading(title),
        if (pieces.isEmpty)
          (context) => Padding(
                padding: const EdgeInsets.all(16),
                child: Text(BastidorStrings.allMounted.of(context), style: RackType.body(p.ink2, size: 15)),
              ),
        for (final piece in pieces)
          (context) => row(pieceInfo(piece).icon, pieceInfo(piece).name.of(context),
              pieceInfo(piece).body.of(context), piece.name),
        if (folders.isNotEmpty) (context) => heading(BastidorStrings.pickFolder),
        for (final f in folders) (context) => row(Icons.folder_sharp, f.name, null, RackSlot.folderId(f.id)),
      ];
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .7),
        child: SafeArea(
          top: false,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: entries.length,
            itemBuilder: (context, i) => entries[i](context),
          ),
        ),
      );
    },
  );
}

/// El panel como sección del móvil, o como ruta si [route].
class PanelPage extends StatefulWidget {
  final bool active;
  final bool route;
  const PanelPage({super.key, required this.active, this.route = false});

  @override
  State<PanelPage> createState() => _PanelPageState();
}

class _PanelPageState extends State<PanelPage> {
  @override
  void didUpdateWidget(PanelPage old) {
    super.didUpdateWidget(old);
    if (old.active && !widget.active && rackEditing.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) => rackEditing.value = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: widget.route,
      child: RackPanelView(
        columns: kPhoneColumns,
        leading: widget.route ? const _RouteBack() : null,
      ),
    );
  }
}

class _RouteBack extends StatelessWidget {
  const _RouteBack();
  @override
  Widget build(BuildContext context) => RackKey(
        icon: Icons.keyboard_arrow_down_sharp,
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        height: 44,
        onPressed: () => Navigator.of(context).maybePop(),
      );
}

/// Abre el panel del móvil ya en modo de montaje.
void openRackEditor(BuildContext context) {
  final shell = SkinShellScope.maybeOf(context);
  if (shell == null) return;
  shell.isDesktop ? shell.setPanelOpen(true) : shell.selectPage(SkinPage.nowPlaying);
  WidgetsBinding.instance.addPostFrameCallback((_) => rackEditing.value = true);
}
