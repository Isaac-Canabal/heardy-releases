import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/skin_provider.dart';
import '../skin_page.dart';
import '../skin_strings.dart';
import 'bastidor_strings.dart';
import 'rack_kit.dart';
import 'rack_layout.dart';
import 'rack_look.dart';
import 'rack_panel.dart';

/// Los valores que cambia un montaje completo.
Map<String, Object> presetOptions(RackBank bank) {
  final preset = kRackPresets[bank]!;
  return {
    'material': preset.material,
    'keys': preset.keys,
    'joint': preset.joint,
    'density': preset.density,
    'labels': preset.labels,
    'selector': preset.selector,
    'shelf': preset.shelf,
    bankOptionKey(kPhoneColumns): bank,
    bankOptionKey(kDesktopColumns): bank,
  };
}

bool isPreset(RackLook look, RackBank bank) {
  final p = kRackPresets[bank]!;
  return look.material == p.material &&
      look.keys == p.keys &&
      look.joint == p.joint &&
      look.density == p.density &&
      look.labels == p.labels &&
      look.selector == p.selector &&
      look.shelf == p.shelf;
}

class RackOptionsPanel extends StatelessWidget {
  const RackOptionsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final p = look.paint;
    final skins = context.read<SkinProvider>();
    Widget section(SkinText title, Widget child, {SkinText? body}) => Padding(
          padding: EdgeInsets.only(bottom: look.gap),
          child: RackPanel(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(header: true, child: Text(title.of(context), style: RackType.title(p.ink, size: 19))),
              if (body != null) ...[
                const SizedBox(height: 2),
                Text(body.of(context), style: RackType.body(p.ink2, size: 13.5)),
              ],
              const SizedBox(height: 10),
              child,
            ]),
          ),
        );
    Widget choice<T extends Enum>(String key, T selected, List<(T, SkinText)> items) => RackChoice<T>(
          items: [for (final (value, label) in items) (value, label.of(context))],
          keyOf: (value) => Key('bastidor_opt_${key}_${value.name}'),
          selected: selected,
          onSelected: (value) => skins.setOption(key, value),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (SkinShellScope.maybeOf(context) != null)
        Padding(
          padding: EdgeInsets.only(bottom: look.gap),
          child: RackKey(
            key: const Key('bastidor_arrange'),
            icon: Icons.build_sharp,
            label: BastidorStrings.arrangeNow.of(context),
            primary: true,
            height: 52,
            onPressed: () => openRackEditor(context),
          ),
        ),
      section(
        BastidorStrings.presets,
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, bank) in RackBank.values.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _Tile(
                key: Key('bastidor_preset_${bank.name}'),
                label: bankName(bank).of(context),
                selected: isPreset(look, bank),
                aspect: .62,
                painter: _PresetPainter(bank),
                onTap: () {
                  for (final e in presetOptions(bank).entries) {
                    skins.setOption(e.key, e.value);
                  }
                },
              ),
            ),
          ],
        ]),
        body: BastidorStrings.presetsBody,
      ),
      section(
        BastidorStrings.material,
        LayoutBuilder(builder: (context, box) {
          final columns = box.maxWidth < MediaQuery.textScalerOf(context).scale(400) ? 3 : 5;
          final width = ((box.maxWidth - 8 * (columns - 1)) / columns).floorToDouble();
          return Wrap(spacing: 8, runSpacing: 10, children: [
            for (final (material, name) in const [
              (RackMaterial.enamel, BastidorStrings.enamel),
              (RackMaterial.graphite, BastidorStrings.graphite),
              (RackMaterial.rust, BastidorStrings.rust),
              (RackMaterial.cobalt, BastidorStrings.cobalt),
              (RackMaterial.chalk, BastidorStrings.chalk),
            ])
              SizedBox(
                width: width,
                child: _Tile(
                  key: Key('bastidor_material_${material.name}'),
                  label: name.of(context),
                  selected: look.material == material,
                  aspect: 1.2,
                  painter: _SwatchPainter(kRackPaints[material]!),
                  onTap: () => skins.setOption('material', material),
                ),
              ),
          ]);
        }),
      ),
      section(
        BastidorStrings.keys,
        choice('keys', look.keys, const [
          (RackKeys.solid, BastidorStrings.keysSolid),
          (RackKeys.flat, BastidorStrings.keysFlat),
          (RackKeys.round, BastidorStrings.keysRound),
        ]),
      ),
      section(
        BastidorStrings.joints,
        Column(children: [
          choice('joint', look.joint, const [
            (RackJoint.apart, BastidorStrings.apart),
            (RackJoint.joined, BastidorStrings.joined),
          ]),
          const SizedBox(height: 8),
          choice('density', look.density, const [
            (RackDensity.compact, BastidorStrings.compact),
            (RackDensity.normal, BastidorStrings.normal),
            (RackDensity.wide, BastidorStrings.wide),
          ]),
        ]),
      ),
      section(
        BastidorStrings.labels,
        choice('labels', look.labels, const [
          (RackLabels.all, BastidorStrings.labelsAll),
          (RackLabels.few, BastidorStrings.labelsFew),
        ]),
      ),
      section(
        BastidorStrings.selector,
        choice('selector', look.selector, const [
          (RackSelector.rotary, BastidorStrings.rotary),
          (RackSelector.slider, BastidorStrings.slider),
        ]),
      ),
      section(
        BastidorStrings.shelf,
        choice('shelf', look.shelf, const [
          (RackShelf.plates, BastidorStrings.plates),
          (RackShelf.list, BastidorStrings.list),
        ]),
      ),
    ]);
  }
}

class _Tile extends StatelessWidget {
  final String label;
  final bool selected;
  final double aspect;
  final CustomPainter painter;
  final VoidCallback onTap;
  const _Tile(
      {super.key,
      required this.label,
      required this.selected,
      required this.aspect,
      required this.painter,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = RackLook.of(context).paint;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              border: Border.all(color: selected ? p.ink : Colors.transparent, width: 3),
              borderRadius: BorderRadius.circular(5),
            ),
            child: AspectRatio(aspectRatio: aspect, child: CustomPaint(painter: painter)),
          ),
          const SizedBox(height: 5),
          Text(label, textAlign: TextAlign.center, style: RackType.label(p.ink, size: 12.5)),
        ]),
      ),
    );
  }
}

/// Chapa, hueco, tecla roja y testigo.
class _SwatchPainter extends CustomPainter {
  final RackPaint p;
  const _SwatchPainter(this.p);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(2)));
    void box(double x, double y, double w, double h, Color c) => canvas.drawRect(
        Rect.fromLTWH(x * size.width, y * size.height, w * size.width, h * size.height), Paint()..color = c);
    box(0, 0, 1, 1, p.plate);
    box(0, .72, .76, .28, p.well);
    box(.76, 0, .24, .72, p.signal);
    box(.76, .72, .24, .28, p.lamp);
  }

  @override
  bool shouldRepaint(_SwatchPainter old) => old.p != p;
}

/// El montaje de fábrica en pequeño, con su material.
class _PresetPainter extends CustomPainter {
  final RackBank bank;
  const _PresetPainter(this.bank);

  @override
  void paint(Canvas canvas, Size size) {
    final preset = kRackPresets[bank]!;
    final p = kRackPaints[preset.material]!;
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(2)));
    canvas.drawRect(Offset.zero & size, Paint()..color = p.chassis);
    final layout = factoryRack(bank, kPhoneColumns);
    const rows = 11;
    final cell = Size(size.width / kPhoneColumns, size.height / rows);
    for (final e in layout.rects.entries) {
      final r = e.value;
      if (r.y >= rows) continue;
      final rect = Rect.fromLTWH(r.x * cell.width + 1, r.y * cell.height + 1, r.w * cell.width - 2, r.h * cell.height - 2);
      final color = switch (RackSlot.pieceOf(e.key)) {
        RackPiece.cover => p.lamp,
        RackPiece.transport => p.signal,
        RackPiece.lyrics || RackPiece.wave || RackPiece.eq || RackPiece.queue || RackPiece.dial => p.well,
        _ => p.plate,
      };
      canvas.drawRect(rect, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_PresetPainter old) => old.bank != bank;
}
