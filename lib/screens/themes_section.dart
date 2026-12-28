import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/skin_provider.dart';
import '../skins/skin.dart';
import '../skins/skin_palette.dart';
import '../skins/skin_registry.dart';
import '../skins/skin_transition.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Ajustes > Temas: una tarjeta por tema; tocarla lo aplica tras un telón breve. Debajo,
/// las opciones propias del que está en uso.
class ThemesSection extends StatelessWidget {
  const ThemesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Nulo en las pruebas que montan Ajustes sueltos.
    final skins = context.watch<SkinProvider?>();
    if (skins == null) return const SizedBox.shrink();
    final options = skins.skin.optionsPanel(context);
    return Container(
      width: double.infinity,
      decoration: AppTheme.glassCard(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.themesIntro, style: TextStyle(color: AppColors.ink(0.7), fontSize: 13)),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 12.0;
              final columns = (constraints.maxWidth / 160).floor().clamp(2, 6);
              final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: 16,
                children: [
                  for (final skin in SkinRegistry.all)
                    SizedBox(
                      width: width.floorToDouble(),
                      child: Builder(builder: (card) => _ThemeCard(
                        skin: skin,
                        palette: skin.palette(skins.optionsOf(skin.id)),
                        selected: skin.id == skins.id,
                        onTap: () => SkinTransition.apply(card, skins, skin),
                      )),
                    ),
                ],
              );
            },
          ),
          if (options != null) ...[
            Divider(height: 36, color: AppColors.divider),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.themesOptionsTitle(skins.skin.name.of(context)),
                    style: TextStyle(color: AppColors.onSurface, fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  key: const Key('skin_options_reset'),
                  onPressed: () => _confirmReset(context, skins),
                  child: Text(l10n.themesReset),
                ),
              ],
            ),
            const SizedBox(height: 8),
            KeyedSubtree(key: ValueKey(skins.id), child: options),
          ],
        ],
      ),
    );
  }
}

/// Restablecer borra también lo que el usuario haya armado (los paneles de
/// Bastidor, por ejemplo), así que se pregunta antes.
Future<void> _confirmReset(BuildContext context, SkinProvider skins) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.themesResetTitle(skins.skin.name.of(context))),
      content: Text(l10n.themesResetBody),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.commonCancel)),
        TextButton(
          key: const Key('skin_options_reset_confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.themesReset),
        ),
      ],
    ),
  );
  if (confirmed == true) await skins.resetOptions();
}

class _ThemeCard extends StatelessWidget {
  final HeardySkin skin;
  final SkinPalette? palette;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeCard({required this.skin, required this.palette, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        key: Key('theme_card_${skin.id.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? AppTheme.primaryLight : AppColors.ink(0.12),
                  width: selected ? 2.5 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: Image.asset(
                  skin.previewAsset,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  cacheWidth: 600,
                  errorBuilder: (_, _, _) => _DrawnPreview(palette),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    skin.name.of(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.onSurface, fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle_rounded, size: 18, color: AppTheme.primaryLight, semanticLabel: l10n.themesActive),
              ],
            ),
            Text(
              skin.tagline.of(context),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.ink(0.6), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// Esquema de una pantalla con la paleta del tema, para el que no trae imagen.
class _DrawnPreview extends StatelessWidget {
  final SkinPalette? palette;
  const _DrawnPreview(this.palette);

  @override
  Widget build(BuildContext context) {
    // Sin paleta son los colores originales, también vistos desde otro tema.
    final (background, ink, tint) = switch (palette) {
      null => (const [Color(0xFF16213E), Color(0xFF0D0D0D)], Colors.white, const Color(0xFF3D5AFE)),
      final p => ([p.backgroundTop, p.backgroundBottom], p.onSurface, p.primary),
    };
    Widget line(double width, double height, Color color) => FractionallySizedBox(
          widthFactor: width,
          child: Container(
            height: height,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(5)),
          ),
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: background),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line(0.5, 10, ink.withValues(alpha: 0.85)),
            line(1, 34, ink.withValues(alpha: 0.12)),
            line(1, 34, ink.withValues(alpha: 0.12)),
            const Spacer(),
            line(1, 22, tint),
          ],
        ),
      ),
    );
  }
}
