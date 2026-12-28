import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/playlist.dart';
import '../../providers/skin_provider.dart';
import '../../widgets/playlist_actions.dart';
import 'sumi_look.dart';
import 'sumi_parts.dart';
import 'sumi_print.dart';
import 'sumi_strings.dart';

Future<void> showSumiPlaylistActions(BuildContext context, Playlist playlist, {List<Widget> extra = const []}) {
  final l10n = AppLocalizations.of(context)!;
  final paper = SumiLook.read(context).paper;
  return showSumiSheet<void>(
    context,
    title: playlist.name,
    builder: (sheet) {
      void go(VoidCallback action) {
        Navigator.pop(sheet);
        action();
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SumiLine(SumiStrings.play.of(context),
            glyph: SumiGlyph.play, onTap: () => go(() => playWholePlaylist(context, playlist))),
        SumiLine(SumiStrings.changePrint.of(context),
            glyph: SumiGlyph.brocha, onTap: () => go(() => showSumiPrintSheet(context, playlist))),
        ...extra,
        SumiLine(l10n.commonRename,
            glyph: SumiGlyph.letra, onTap: () => go(() => showRenamePlaylist(context, playlist))),
        SumiLine(l10n.commonDelete,
            glyph: SumiGlyph.cerrar,
            color: paper.isDark ? paper.seal : const Color(0xFF85200F),
            onTap: () => go(() => confirmDeletePlaylist(context, playlist))),
      ]);
    },
  );
}

/// Elige lámina y color de una lista. Se guarda al tocar.
Future<void> showSumiPrintSheet(BuildContext context, Playlist playlist) => showSumiSheet<void>(
      context,
      title: SumiStrings.printTitle.of(context),
      builder: (_) => _PrintPicker(playlist: playlist),
    );

class _PrintPicker extends StatelessWidget {
  final Playlist playlist;
  const _PrintPicker({required this.playlist});

  @override
  Widget build(BuildContext context) {
    final look = SumiLook.of(context), paper = look.paper;
    final art = look.artworkOf(playlist.id);
    final skins = context.read<SkinProvider>();
    void save(SumiArtwork? next) => saveSumiArtwork(skins, playlist.id, next);

    Widget choice({required Key key, required String label, required bool on, required VoidCallback onTap, required Widget child}) =>
        Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: Semantics(
            button: true,
            selected: on,
            label: label,
            child: SumiTap(
              key: key,
              radius: BorderRadius.circular(16),
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: on ? paper.text : Colors.transparent, width: 2),
                ),
                child: child,
              ),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(playlist.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: sumiText(17, paper.text2)),
        const SizedBox(height: 14),
        Text(SumiStrings.colour.of(context), style: sumiText(17, paper.text, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        Row(children: [
          for (final earth in SumiEarth.values)
            Expanded(
              child: choice(
                key: Key('sumi_earth_${earth.name}'),
                label: SumiStrings.earths[earth.name]!.of(context),
                on: art.earth == earth,
                onTap: () => save(SumiArtwork(art.motif, earth)),
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(color: paper.of(earth).field, borderRadius: BorderRadius.circular(11)),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 16),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 4,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [
            for (final motif in SumiMotif.values)
              choice(
                key: Key('sumi_motif_${motif.name}'),
                label: SumiStrings.motifs[motif.name]!.of(context),
                on: art.motif == motif,
                onTap: () => save(SumiArtwork(motif, art.earth)),
                child: SumiPictogram(artwork: SumiArtwork(motif, art.earth), paper: paper, radius: 11),
              ),
          ],
        ),
        const SizedBox(height: 16),
        SumiButton(SumiStrings.originalPrint.of(context),
            onTap: art == SumiArtwork.forId(playlist.id) ? null : () => save(null)),
      ]),
    );
  }
}
