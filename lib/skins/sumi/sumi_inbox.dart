import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/music_provider.dart';
import '../../screens/cloud_library_screen.dart';
import '../../screens/logic/inbox_flow_mixin.dart';
import '../../widgets/guide_target.dart';
import 'sumi_look.dart';
import 'sumi_parts.dart';
import 'sumi_print.dart';

class SumiInbox extends StatefulWidget {
  const SumiInbox({super.key});
  @override
  State<SumiInbox> createState() => _SumiInboxState();
}

class _SumiInboxState extends State<SumiInbox> with InboxFlowMixin {
  @override
  Future<void> Function(BuildContext context)? get importAudioOverride => null;

  @override
  Widget build(BuildContext context) {
    final hasFolder = context.watch<MusicProvider>().libraryRootUri != null;
    final l10n = AppLocalizations.of(context)!;
    final paper = SumiLook.of(context).paper;
    final songs = visibleInboxSongs;
    final all = songs.isNotEmpty && selectedIds.length == songs.length;

    final content = CustomScrollView(slivers: [
      if (hasFolder && !inboxLoading)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(sumiGutter, 4, sumiGutter, 0),
            child: SumiTabs<bool>(
              items: [
                (false, l10n.inboxTabActive(inboxSongs.length)),
                (true, l10n.inboxTabIgnored(ignoredInboxSongs.length)),
              ],
              value: showingIgnored,
              color: paper.text,
              onChanged: showIgnoredTab,
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: GuideTarget(
            GuideTargetId.inboxOtherDevices,
            child: SumiLine(l10n.cloudLibInboxRow,
                glyph: SumiGlyph.libro,
                trailing: SumiIcon(SumiGlyph.adelante, size: 18, color: paper.text2),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => const CloudLibraryScreen()))),
          ),
        ),
      ),
      if (hasFolder && songs.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SumiLine(
              all ? l10n.inboxSelectNone : l10n.inboxSelectAll,
              note: showingIgnored ? l10n.inboxSubtitleIgnored : l10n.inboxSubtitleLoose,
              trailing: _Mark(all),
              onTap: toggleSelectAll,
            ),
          ),
        ),
      if (inboxLoading)
        const SliverToBoxAdapter(child: SumiLoading())
      else if (!hasFolder)
        SliverToBoxAdapter(
          child: SumiEmpty(
            title: l10n.inboxNoFolderTitle,
            body: l10n.inboxNoFolderBody,
            action: GuideTarget(
              GuideTargetId.chooseFolder,
              child: SumiButton(l10n.settingsChooseFolder, filled: true, onTap: pickLibraryFolder),
            ),
          ),
        )
      else if (songs.isEmpty)
        SliverToBoxAdapter(
          child: SumiEmpty(
            title: showingIgnored ? l10n.inboxNoIgnoredTitle : l10n.inboxEmptyTitle,
            body: showingIgnored ? l10n.inboxNoIgnoredBody : l10n.inboxEmptyBody,
            earth: SumiEarth.musgo,
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          sliver: SliverList.builder(
            itemCount: songs.length,
            itemBuilder: (context, i) {
              final song = songs[i];
              final on = selectedIds.contains(song.id);
              return Semantics(
                checked: on,
                child: SumiSongRow(
                  title: song.title,
                  artist: song.artist.isEmpty ? l10n.commonUnknownArtist : song.artist,
                  time: song.duration > 0 ? sumiTime(song.duration) : null,
                  cover: (path: song.artPath, url: null),
                  trailing: Padding(padding: const EdgeInsets.fromLTRB(14, 0, 12, 0), child: _Mark(on)),
                  onTap: () => setState(() => on ? selectedIds.remove(song.id) : selectedIds.add(song.id)),
                ),
              );
            },
          ),
        ),
    ]);

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SumiHead(l10n.inboxTitle, actions: [
              GuideTarget(
                GuideTargetId.inboxImport,
                child: SumiTool(SumiGlyph.anadir,
                    key: const Key('inbox_import_audio'),
                    label: l10n.audioImportAction,
                    color: paper.text,
                    onTap: importAudioFile),
              ),
              GuideTarget(
                GuideTargetId.inboxRescan,
                child: Tooltip(
                  message: l10n.exploreRefreshTooltip,
                  child: SumiTap(
                    onTap: scanning ? null : scanLibrary,
                    child: SizedBox.square(
                      dimension: 48,
                      child: Center(
                        child: scanning
                            ? SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: paper.text))
                            : Icon(Icons.refresh_rounded, color: paper.text, size: 26),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
            Expanded(child: content),
            if (selectedIds.isNotEmpty)
              DecoratedBox(
                decoration: BoxDecoration(border: Border(top: BorderSide(color: paper.text, width: 1.5))),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(sumiGutter, 12, sumiGutter, 12),
                  child: showingIgnored
                      ? SizedBox(
                          width: double.infinity,
                          child: SumiButton(l10n.inboxRestoreButton(selectedIds.length),
                              filled: true, onTap: restoreSelected))
                      : Row(children: [
                          Expanded(
                              child: SumiButton(l10n.inboxIgnoreButton(selectedIds.length), onTap: ignoreSelected)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SumiButton(l10n.inboxAssignButton(selectedIds.length),
                                filled: true, onTap: assignSelected),
                          ),
                        ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  final bool on;
  const _Mark(this.on);
  @override
  Widget build(BuildContext context) {
    final paper = SumiLook.of(context).paper;
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ? paper.text : null,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: on ? paper.text : paper.text2, width: 1.5),
      ),
      child: on ? SumiIcon(SumiGlyph.hecho, size: 15, color: paper.paper) : null,
    );
  }
}
