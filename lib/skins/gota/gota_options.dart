import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/playlist.dart';
import '../../providers/skin_provider.dart';
import '../../widgets/playlist_actions.dart';
import '../skin.dart';
import '../skin_options.dart';
import '../skin_page.dart';
import 'gota_icons.dart';
import 'gota_palette.dart';
import 'gota_pictograms.dart';
import 'gota_strings.dart';
import 'gota_widgets.dart';

/// Tinta, fondo, personaje y carátulas. Se usa en Ajustes > Temas y en la hoja
/// «Personalizar» de Inicio.
class GotaOptionsPanel extends StatelessWidget {
  const GotaOptionsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final skins = context.read<SkinProvider>();
    final options = context.select<SkinProvider, SkinOptions>((s) => s.optionsOf(SkinId.gota));
    final tones = GotaTones.of(context);
    void set(String key, Object value) => skins.setOption(key, value, of: SkinId.gota);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(GotaStrings.inkTitle.of(context), style: GotaType.strong(16, tones.text)),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, box) {
          final wide = MediaQuery.textScalerOf(context).scale(14) < 17 && box.maxWidth > 290;
          final width = box.maxWidth / (wide ? 4 : 2);
          return Wrap(
            children: [
              for (final ink in GotaInk.values)
                SizedBox(width: width, child: _InkChoice(ink, selected: ink == tones.source, onTap: () => set(GotaOptions.ink, ink))),
            ],
          );
        }),
        const SizedBox(height: 18),
        Text(GotaStrings.backgroundTitle.of(context), style: GotaType.strong(16, tones.text)),
        const SizedBox(height: 10),
        GotaSegments<GotaBackground>(
          options: {
            for (final b in GotaBackground.values) b: GotaStrings.backgroundNames[b.name]!.of(context),
          },
          value: tones.background,
          keyOf: (b) => Key('gota_background_${b.name}'),
          onChanged: (b) => set(GotaOptions.background, b),
        ),
        const SizedBox(height: 12),
        GotaSwitchRow(
          key: const Key('gota_character_switch'),
          label: GotaStrings.showGota.of(context),
          value: tones.character,
          onChanged: (v) => set(GotaOptions.character, v),
        ),
        GotaSwitchRow(
          key: const Key('gota_covers_switch'),
          label: GotaStrings.showCovers.of(context),
          detail: GotaStrings.showCoversBody.of(context),
          value: options.flag(GotaOptions.covers),
          onChanged: (v) => set(GotaOptions.covers, v),
        ),
      ],
    );
  }
}

class _InkChoice extends StatelessWidget {
  const _InkChoice(this.ink, {required this.selected, required this.onTap});
  final GotaInk ink;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final name = GotaStrings.inkNames[ink.name]!.of(context);
    return GotaTap(
      key: Key('gota_ink_${ink.name}'),
      onTap: onTap,
      selected: selected,
      label: name,
      radius: 18,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? tones.text : tones.text.withValues(alpha: 0), width: 2.2),
        ),
        child: Column(
          children: [
            CustomPaint(size: const Size(44, 51), painter: _InkDropPainter(ink, tones.line)),
            const SizedBox(height: 6),
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: selected ? GotaType.heading(14, tones.text) : GotaType.text(14, tones.text)),
          ],
        ),
      ),
    );
  }
}

class _InkDropPainter extends CustomPainter {
  const _InkDropPainter(this.ink, this.line);
  final GotaInk ink;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    final drop = Path()
      ..moveTo(24, 3)
      ..cubicTo(24, 3, 6, 22, 6, 35)
      ..arcToPoint(const Offset(42, 35), radius: const Radius.circular(18), clockwise: false)
      ..cubicTo(42, 22, 24, 3, 24, 3)
      ..close();
    canvas
      ..drawPath(drop, Paint()..color = ink.ink)
      ..drawPath(
          drop,
          Paint()
            ..color = line
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5)
      ..drawCircle(const Offset(24, 36), 8.5, Paint()..color = ink.accent);
  }

  @override
  bool shouldRepaint(_InkDropPainter old) => old.ink != ink || old.line != line;
}

Future<void> showGotaCustomize(BuildContext context) {
  final shell = SkinShellScope.maybeOf(context);
  return showGotaSheet<void>(
    context,
    title: GotaStrings.customize.of(context),
    builder: (sheet) => Column(
      children: [
        const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: GotaOptionsPanel()),
        const SizedBox(height: 8),
        if (shell != null)
          GotaAction(GotaIcons.settings, GotaStrings.allSettings.of(sheet), onTap: () {
            Navigator.of(sheet).pop();
            shell.selectPage(SkinPage.settings);
          }),
      ],
    ),
  );
}

/// Lo que se puede hacer con una playlist desde fuera de ella.
Future<void> showGotaPlaylistActions(BuildContext context, Playlist playlist) {
  final l10n = AppLocalizations.of(context)!;
  return showGotaSheet<void>(
    context,
    title: playlist.name,
    builder: (sheet) {
      void leave(VoidCallback then) {
        Navigator.of(sheet).pop();
        then();
      }

      return Column(
        children: [
          GotaAction(GotaIcons.play, GotaStrings.play.of(sheet),
              onTap: () => leave(() => playWholePlaylist(context, playlist))),
          GotaAction(GotaIcons.image, GotaStrings.changeIcon.of(sheet),
              key: const Key('gota_change_icon'), onTap: () => leave(() => showGotaIconPicker(context, playlist))),
          GotaAction(GotaIcons.pencil, l10n.commonRename,
              onTap: () => leave(() => showRenamePlaylist(context, playlist))),
          GotaAction(GotaIcons.trash, l10n.commonDelete,
              color: Theme.of(sheet).colorScheme.error,
              onTap: () => leave(() => confirmDeletePlaylist(context, playlist))),
        ],
      );
    },
  );
}

/// Los dibujos disponibles, la carátula y volver al automático.
Future<void> showGotaIconPicker(BuildContext context, Playlist playlist) {
  final skins = context.read<SkinProvider>();
  void choose(String? name) {
    final icons = {...skins.optionsOf(SkinId.gota).object(GotaOptions.icons)};
    name == null ? icons.remove(playlist.id) : icons[playlist.id] = name;
    skins.setOption(GotaOptions.icons, icons.isEmpty ? null : icons, of: SkinId.gota);
  }

  return showGotaSheet<void>(
    context,
    title: GotaStrings.changeIcon.of(context),
    builder: (sheet) {
      final tones = GotaTones.of(sheet);
      final chosen = sheet.select<SkinProvider, Object?>(
          (s) => s.optionsOf(SkinId.gota).object(GotaOptions.icons)[playlist.id]);
      Widget option(String? name, String label, Widget disc) => GotaTap(
            key: Key('gota_icon_${name ?? 'auto'}'),
            onTap: () {
              choose(name);
              Navigator.of(sheet).pop();
            },
            selected: chosen == name,
            label: label,
            radius: 20,
            child: Container(
              width: 92,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: chosen == name ? tones.text : tones.text.withValues(alpha: 0), width: 2.2),
              ),
              child: Column(
                children: [
                  disc,
                  const SizedBox(height: 6),
                  Text(label,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: GotaType.text(13, tones.text)),
                ],
              ),
            ),
          );

      Widget glyph(GotaIcons icon) => Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration:
                BoxDecoration(shape: BoxShape.circle, border: Border.all(color: tones.text, width: 1.8)),
            child: GotaIcon(icon, color: tones.text, size: 28),
          );

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          runSpacing: 4,
          children: [
            option(null, GotaStrings.automatic.of(sheet), glyph(GotaIcons.drop)),
            option(GotaOptions.coverChoice, GotaStrings.cover.of(sheet), glyph(GotaIcons.image)),
            for (final p in GotaPictogram.values)
              option(p.name, p.label.of(sheet), GotaPictogramDisc(p, size: 64, tones: tones)),
          ],
        ),
      );
    },
  );
}
