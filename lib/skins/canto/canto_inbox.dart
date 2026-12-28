import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/song.dart';
import '../../providers/music_provider.dart';
import '../../screens/cloud_library_screen.dart';
import '../../screens/logic/inbox_flow_mixin.dart';
import '../../widgets/guide_target.dart';
import '../skin_page.dart';
import 'canto_logic.dart';
import 'canto_options.dart';
import 'canto_spine.dart';
import 'canto_strings.dart';
import 'canto_widgets.dart';

/// La Bandeja: discos sin estante, tumbados en una pila para repartirlos.
class CantoInbox extends StatefulWidget {
  const CantoInbox({super.key});

  @override
  State<CantoInbox> createState() => _CantoInboxState();
}

class _CantoInboxState extends State<CantoInbox> with InboxFlowMixin {
  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    final folder = context.select<MusicProvider, String?>((m) => m.libraryRootUri);
    final shell = SkinShellScope.maybeOf(context);
    final songs = visibleInboxSongs;
    final all = songs.isNotEmpty && selectedIds.length == songs.length;
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CantoHeader(
                l10n.inboxTitle,
                onBack: shell == null || shell.isDesktop ? null : () => shell.selectPage(SkinPage.home),
                actions: [
                  GuideTarget(
                    GuideTargetId.inboxImport,
                    child: IconButton(
                      key: const Key('inbox_import_audio'),
                      tooltip: l10n.audioImportAction,
                      icon: Icon(Icons.file_open_outlined, color: look.ink),
                      onPressed: importAudioFile,
                    ),
                  ),
                  GuideTarget(
                    GuideTargetId.inboxRescan,
                    child: IconButton(
                      tooltip: CantoStrings.rescan.of(context),
                      icon: scanning
                          ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: look.ink))
                          : Icon(Icons.refresh_rounded, color: look.ink),
                      onPressed: scanning ? null : scanLibrary,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: kCantoGutter - 8),
                child: Wrap(
                  children: [
                    if (folder != null && !inboxLoading) ...[
                      CantoLink(l10n.inboxTabActive(inboxSongs.length), selected: !showingIgnored, onTap: () => showIgnoredTab(false)),
                      CantoLink(l10n.inboxTabIgnored(ignoredInboxSongs.length), selected: showingIgnored, onTap: () => showIgnoredTab(true)),
                    ],
                    GuideTarget(
                      GuideTargetId.inboxOtherDevices,
                      child: CantoLink(l10n.cloudLibInboxRow,
                          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CloudLibraryScreen()))),
                    ),
                  ],
                ),
              ),
              if (songs.isNotEmpty)
                InkWell(
                  onTap: toggleSelectAll,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: kCantoGutter, vertical: 10),
                    child: Row(children: [
                      Icon(all ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: look.ink),
                      const SizedBox(width: 12),
                      Expanded(child: Text(all ? l10n.inboxSelectNone : l10n.inboxSelectAll, style: TextStyle(color: look.ink, fontSize: 15, fontWeight: FontWeight.w600))),
                    ]),
                  ),
                ),
              Expanded(child: _content(look, l10n, folder, songs)),
              if (selectedIds.isNotEmpty) _bar(look, l10n),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(CantoLook look, AppLocalizations l10n, String? folder, List<Song> songs) {
    if (inboxLoading) return const Center(child: CircularProgressIndicator());
    if (folder == null) {
      return CantoEmpty(
        title: l10n.inboxNoFolderTitle,
        body: l10n.inboxNoFolderBody,
        action: GuideTarget(GuideTargetId.chooseFolder, child: CantoButton(l10n.settingsChooseFolder, onTap: pickLibraryFolder)),
      );
    }
    if (songs.isEmpty) {
      return showingIgnored
          ? CantoEmpty(title: l10n.inboxNoIgnoredTitle, body: l10n.inboxNoIgnoredBody)
          : CantoEmpty(title: l10n.inboxEmptyTitle, body: l10n.inboxEmptyBody);
    }
    final metrics = SpineMetrics(look, const {});
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(kCantoGutter, 4, kCantoGutter, 20),
      itemExtent: 55,
      itemCount: songs.length,
      itemBuilder: (context, i) {
        final s = songs[i];
        final on = selectedIds.contains(s.id);
        void toggle() => setState(() => on ? selectedIds.remove(s.id) : selectedIds.add(s.id));
        return Semantics(
          button: true,
          selected: on,
          label: '${s.title}, ${s.artist}',
          excludeSemantics: true,
          onTap: toggle,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: toggle,
            // El elegido sale un poco de la pila.
            child: AnimatedPadding(
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              padding: EdgeInsets.fromLTRB(on ? 18 : 0, 0, on ? 0 : 18, 3),
              child: CantoLyingSpine(
                item: SpineItem.of(s),
                metrics: metrics,
                playing: on,
                shelfId: 'bandeja',
                trailing: SizedBox.square(dimension: 44, child: Icon(on ? Icons.check_rounded : Icons.add_rounded, size: 20)),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _bar(CantoLook look, AppLocalizations l10n) => Container(
        decoration: BoxDecoration(color: look.paper, border: Border(top: BorderSide(color: look.line))),
        padding: const EdgeInsets.fromLTRB(kCantoGutter, 12, kCantoGutter, 12),
        child: showingIgnored
            ? CantoButton(l10n.inboxRestoreButton(selectedIds.length), onTap: restoreSelected)
            : Row(children: [
                Expanded(child: CantoButton(l10n.inboxIgnoreButton(selectedIds.length), quiet: true, onTap: ignoreSelected)),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: CantoButton(l10n.inboxAssignButton(selectedIds.length), onTap: assignSelected)),
              ]),
      );
}
