import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/skin_provider.dart';
import '../skin.dart';
import '../skin_options.dart';
import '../skin_strings.dart';
import 'canto_lettering.dart';
import 'canto_options.dart';
import 'canto_strings.dart';

/// Las opciones de Canto, en la sección «Temas» de Ajustes.
class CantoOptionsPanel extends StatefulWidget {
  const CantoOptionsPanel({super.key});

  @override
  State<CantoOptionsPanel> createState() => _CantoOptionsPanelState();
}

class _CantoOptionsPanelState extends State<CantoOptionsPanel> {
  bool _all = false;

  void _set(String key, Enum value) => context.read<SkinProvider>().setOption(key, value.name, of: SkinId.canto);

  Future<void> _preset(CantoPreset p) async {
    final skins = context.read<SkinProvider>();
    await skins.resetOptions(SkinId.canto);
    if (p != CantoPreset.calma) await skins.setOption(CantoKeys.preset, p.name, of: SkinId.canto);
  }

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(look, CantoStrings.presetTitle),
        LayoutBuilder(builder: (context, box) {
          final columns = box.maxWidth > 560 ? 6 : 3;
          final w = (box.maxWidth - 8 * (columns - 1)) / columns;
          return Wrap(
            spacing: 8,
            runSpacing: 12,
            children: [for (final p in CantoPreset.values) SizedBox(width: w, child: _presetCard(look, p))],
          );
        }),
        _title(look, CantoStrings.wallTitle),
        Wrap(spacing: 4, runSpacing: 4, children: [for (final w in CantoWall.values) _wall(look, w)]),
        _choice(look, CantoStrings.storageTitle, CantoKeys.storage, CantoStorage.values, CantoStrings.storages, look.storage),
        _choice(look, CantoStrings.detailTitle, CantoKeys.detail, CantoDetail.values, CantoStrings.details, look.detail),
        _choice(look, CantoStrings.insideTitle, CantoKeys.inside, CantoInside.values, CantoStrings.insides, look.inside),
        _choice(look, CantoStrings.handTitle, CantoKeys.hand, CantoHand.values, CantoStrings.hands, look.hand),
        const SizedBox(height: 14),
        InkWell(
          key: const Key('canto_more_options'),
          onTap: () => setState(() => _all = !_all),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              Expanded(child: Text(CantoStrings.moreOptions.of(context), style: TextStyle(color: look.ink, fontSize: 15, fontWeight: FontWeight.w700))),
              Icon(_all ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: look.ink),
            ]),
          ),
        ),
        if (_all) ...[
          _choice(look, CantoStrings.letterTitle, CantoKeys.letter, CantoLetter.values, CantoStrings.letters, look.letter),
          _choice(look, CantoStrings.widthTitle, CantoKeys.width, CantoWidthBy.values, CantoStrings.widths, look.widthBy),
          _choice(look, CantoStrings.heightTitle, CantoKeys.height, CantoHeightBy.values, CantoStrings.heights, look.heightBy),
          _choice(look, CantoStrings.colorTitle, CantoKeys.color, CantoColorBy.values, CantoStrings.colors, look.colorBy),
          _choice(look, CantoStrings.orderTitle, CantoKeys.order, CantoOrder.values, CantoStrings.orders, look.order),
          _choice(look, CantoStrings.densityTitle, CantoKeys.density, CantoDensity.values, CantoStrings.densities, look.density),
          _choice(look, CantoStrings.readingTitle, CantoKeys.reading, CantoReading.values, CantoStrings.readings, look.reading),
        ],
      ],
    );
  }

  Widget _title(CantoLook look, SkinText text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Semantics(
          header: true,
          child: Text(text.of(context), style: TextStyle(color: look.ink, fontSize: 14, fontWeight: FontWeight.w700)),
        ),
      );

  Widget _presetCard(CantoLook look, CantoPreset p) {
    final on = look.preset == p;
    final mini = CantoLook(const SkinOptions().copyWith(CantoKeys.preset, p.name));
    return Semantics(
      button: true,
      selected: on,
      label: CantoStrings.presets[p.index].of(context),
      excludeSemantics: true,
      child: InkWell(
        key: Key('canto_preset_${p.name}'),
        onTap: () => _preset(p),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 84,
              foregroundDecoration: BoxDecoration(border: Border.all(color: on ? look.pop : look.line, width: on ? 3 : 1)),
              child: RepaintBoundary(child: CustomPaint(painter: _ShelfPreview(mini), size: Size.infinite)),
            ),
            const SizedBox(height: 5),
            Text(CantoStrings.presets[p.index].of(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CantoLettering.heading(mini, 14, color: look.ink)),
          ],
        ),
      ),
    );
  }

  Widget _wall(CantoLook look, CantoWall w) {
    final on = look.wall == w;
    final name = CantoStrings.walls[w.index].of(context);
    return Tooltip(
      message: name,
      child: Semantics(
        button: true,
        selected: on,
        label: name,
        child: InkWell(
          key: Key('canto_wall_${w.name}'),
          onTap: () => _set(CantoKeys.wall, w),
          child: Container(
            width: 56,
            height: 56,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(border: Border.all(color: on ? look.ink : Colors.transparent, width: 2)),
            child: DecoratedBox(
              decoration: BoxDecoration(color: w.wall, border: Border.all(color: look.line)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                const SizedBox(width: 6),
                Container(width: 9, height: 34, color: w.pop),
                const SizedBox(width: 2),
                Container(width: 13, height: 34, color: w.tone),
                const SizedBox(width: 2),
                Container(width: 7, height: 34, color: w.paper),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _choice<T extends Enum>(CantoLook look, SkinText title, String key, List<T> values, List<SkinText> labels, T current) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(look, title),
          Wrap(
            spacing: 3,
            runSpacing: 3,
            children: [
              for (final v in values)
                Semantics(
                  button: true,
                  selected: v == current,
                  child: Material(
                    color: v == current ? look.ink : look.barSoft,
                    child: InkWell(
                      key: Key('canto_${key}_${v.name}'),
                      onTap: () => _set(key, v),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Center(
                          widthFactor: 1,
                          heightFactor: 1,
                          child: Text(labels[v.index].of(context),
                              style: TextStyle(color: v == current ? look.wall.wall : look.ink, fontSize: 14, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
}

/// Dos estantes en pequeño con los colores y la forma de guardar del juego.
class _ShelfPreview extends CustomPainter {
  final CantoLook look;
  _ShelfPreview(this.look);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = look.wall.wall);
    canvas.clipRect(Offset.zero & size);
    final tones = [
      look.pop,
      for (final t in look.softTones) t.$1,
      if (!look.calm) look.wall.board,
    ];
    final p = Paint();
    final board = Paint()..color = look.calm ? look.line : look.wall.board;
    final h = size.height / 2;
    var k = 0;
    for (var shelf = 0; shelf < 2; shelf++) {
      final floor = h * (shelf + 1) - 7;
      var x = 8.0;
      while (x < size.width) {
        p.color = tones[(k * 2 + shelf) % tones.length];
        switch (look.storage) {
          case CantoStorage.canto:
            final w = const [6.0, 9.0, 5.0, 11.0, 7.0][k % 5];
            final top = look.heightBy == CantoHeightBy.igual ? 0.0 : (k * 5 % 9).toDouble();
            canvas.drawRect(Rect.fromLTRB(x, h * shelf + 9 + top, x + w, floor), p);
            x += w + 1.5;
          case CantoStorage.pilas:
            for (var i = 0; i < 4; i++) {
              p.color = tones[(k + i * 2) % tones.length];
              canvas.drawRect(Rect.fromLTWH(x + (i % 2) * 2, floor - 6.0 * (i + 1), 28, 5), p);
            }
            x += 36;
          case CantoStorage.frente:
            canvas.drawRect(Rect.fromLTWH(x, floor - 24, 24, 24), p);
            x += 27;
        }
        k++;
      }
      canvas.drawRect(Rect.fromLTRB(0, floor, size.width, floor + (look.calm ? 2 : 4)), board);
    }
  }

  @override
  bool shouldRepaint(_ShelfPreview old) => false;
}
