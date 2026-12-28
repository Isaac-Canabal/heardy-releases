import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/skin_provider.dart';
import '../../theme/app_colors.dart';
import '../skin_strings.dart';
import 'noir_art.dart';
import 'noir_home.dart';
import 'noir_strings.dart';
import 'noir_style.dart';
import 'noir_widgets.dart';

/// Opciones de Noir en Ajustes > Temas; se aplican al tocarlas.
class NoirOptions extends StatelessWidget {
  const NoirOptions({super.key});

  @override
  Widget build(BuildContext context) {
    final look = NoirLook.of(context);
    final skins = context.read<SkinProvider>();
    Widget title(SkinText text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 9),
        child: Text(text.of(context), style: noirSans(14, weight: FontWeight.w600)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      title(NoirStrings.color),
      Wrap(spacing: 10, runSpacing: 8, children: [
        for (final accent in NoirAccent.values)
          _Swatch(
              accent: accent,
              selected: accent == look.accent,
              onTap: () => skins.setOption(NoirLook.kAccent, accent.name)),
      ]),
      const SizedBox(height: 6),
      Text(NoirStrings.colorHint.of(context), style: noirSans(12.5, color: NoirColors.soft)),
      title(NoirStrings.player),
      Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: NoirSegments<NoirPlayerStyle>(
            items: {
              NoirPlayerStyle.vinilo: NoirStrings.vinyl.of(context),
              NoirPlayerStyle.portada: NoirStrings.cover.of(context),
            },
            value: look.player,
            onChanged: (v) => skins.setOption(NoirLook.kPlayer, v.name),
            keyOf: (v) => 'noir_player_${v.name}',
          ),
        ),
      ),
      const SizedBox(height: 8),
      NoirSwitchRow(
          key: const Key('noir_glow'),
          label: NoirStrings.glow.of(context),
          hint: NoirStrings.glowHint.of(context),
          value: look.glow,
          onChanged: (v) => skins.setOption(NoirLook.kGlow, v)),
      NoirSwitchRow(
          key: const Key('noir_tint'),
          label: NoirStrings.tint.of(context),
          hint: NoirStrings.tintHint.of(context),
          value: look.tintCovers,
          onChanged: (v) => skins.setOption(NoirLook.kTint, v)),
      title(NoirStrings.homeSections),
      const NoirHomeSections(),
    ]);
  }
}

/// La misma ilustración con cada luz.
class _Swatch extends StatelessWidget {
  final NoirAccent accent;
  final bool selected;
  final VoidCallback onTap;
  const _Swatch({required this.accent, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final matrix = noirArtMatrix(accent);
    final art = Image.asset('assets/skins/noir/${kNoirScenes.first}.webp',
        fit: BoxFit.cover, cacheWidth: 200, excludeFromSemantics: true);
    return Semantics(
      selected: selected,
      child: NoirPress(
        key: Key('noir_accent_${accent.name}'),
        onTap: onTap,
        label: accent.label.of(context),
        radius: BorderRadius.circular(13),
        child: SizedBox(
          width: 74,
          child: Column(children: [
            Container(
              height: 58,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: selected ? accent.light : NoirColors.line, width: selected ? 2 : 1)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: SizedBox.expand(
                    child: matrix == null ? art : ColorFiltered(colorFilter: ColorFilter.matrix(matrix), child: art)),
              ),
            ),
            const SizedBox(height: 6),
            Text(accent.label.of(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: noirSans(12.5,
                    color: selected ? AppColors.onSurface : NoirColors.soft,
                    weight: selected ? FontWeight.w600 : FontWeight.w400)),
          ]),
        ),
      ),
    );
  }
}
