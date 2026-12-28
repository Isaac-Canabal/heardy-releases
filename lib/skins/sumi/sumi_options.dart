import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/skin_provider.dart';
import '../skin.dart';
import 'sumi_look.dart';
import 'sumi_parts.dart';
import 'sumi_print.dart';
import 'sumi_strings.dart';

/// Papel, estación y lo que se enseña. También se ve con otro tema puesto, así
/// que lee las opciones de Sumi y no las del tema activo.
class SumiOptions extends StatelessWidget {
  const SumiOptions({super.key});

  @override
  Widget build(BuildContext context) {
    final skins = context.watch<SkinProvider>();
    final look = SumiLook.from(skins.optionsOf(SkinId.sumi));
    void set(String key, Object? value) => skins.setOption(key, value, of: SkinId.sumi);
    final text = look.paper.text;

    Widget group(String label, List<Widget> choices) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: sumiText(17, text, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < choices.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: choices[i]),
            ],
          ]),
          const SizedBox(height: 18),
        ]);

    Widget choice(Key key, String label, bool on, VoidCallback onTap, Widget sample) => Semantics(
          button: true,
          selected: on,
          child: SumiTap(
            key: key,
            onTap: onTap,
            child: Column(children: [
              Container(
                height: 66,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: on ? text : look.paper.line, width: on ? 2 : 1.5),
                ),
                child: ClipRRect(borderRadius: BorderRadius.circular(9), child: sample),
              ),
              const SizedBox(height: 5),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sumiText(15, text, weight: on ? FontWeight.w700 : FontWeight.w500)),
            ]),
          ),
        );

    return Material(
      color: look.paper.paper,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          group(SumiStrings.paper.of(context), [
            for (final p in SumiPaper.values)
              choice(
                Key('sumi_paper_${p.name}'),
                SumiStrings.papers[p.name]!.of(context),
                look.paper == p,
                () => set(SumiLook.paperKey, p),
                ColoredBox(
                  color: p.paper,
                  child: Center(child: SumiDot(color: p.of(SumiEarth.ocre).field, size: 34)),
                ),
              ),
          ]),
          group(SumiStrings.season.of(context), [
            for (final s in SumiSeason.values)
              choice(
                Key('sumi_season_${s.name}'),
                SumiStrings.seasons[s.name]!.of(context),
                look.season == s,
                () => set(SumiLook.seasonKey, s),
                ColoredBox(
                  color: look.paper.of(SumiEarth.arena).field,
                  child: SumiPlateLayer(
                    plate: ('planta', s, look.paper),
                    paint: (art, canvas, size) {
                      final scale = size.height / 235;
                      canvas
                        ..save()
                        ..translate((size.width - 200 * scale) / 2, 0)
                        ..scale(scale)
                        ..translate(60, 225);
                      art.paint(canvas, 'planta/${s.name}', sumiInksFor(look.paper, SumiEarth.arena));
                      canvas.restore();
                    },
                  ),
                ),
              ),
          ]),
          Text(SumiStrings.playerShows.of(context), style: sumiText(17, text, weight: FontWeight.w700)),
          SumiTabs<bool>(
            items: [(false, SumiStrings.print.of(context)), (true, SumiStrings.cover.of(context))],
            value: look.playerCover,
            color: text,
            keyOf: (v) => Key('sumi_player_${v ? 'cover' : 'print'}'),
            onChanged: (v) => set(SumiLook.playerCoverKey, v),
          ),
          const SizedBox(height: 12),
          _Toggle(
            key: const Key('sumi_covers'),
            label: SumiStrings.covers.of(context),
            value: look.covers,
            look: look,
            onChanged: (v) => set(SumiLook.coversKey, v),
          ),
          _Toggle(
            key: const Key('sumi_vertical'),
            label: SumiStrings.vertical.of(context),
            note: SumiStrings.verticalNote.of(context),
            value: look.vertical,
            look: look,
            onChanged: (v) => set(SumiLook.verticalKey, v),
          ),
        ]),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  final String label;
  final String? note;
  final bool value;
  final SumiLook look;
  final ValueChanged<bool> onChanged;
  const _Toggle({super.key, required this.label, this.note, required this.value, required this.look, required this.onChanged});

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: value,
        onChanged: onChanged,
        activeThumbColor: look.paper.paper,
        activeTrackColor: look.paper.text,
        inactiveThumbColor: look.paper.text,
        inactiveTrackColor: look.paper.paper,
        title: Text(label, style: sumiText(18, look.paper.text)),
        subtitle: note == null ? null : Text(note!, style: sumiText(15, look.paper.text2)),
      );
}
