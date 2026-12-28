import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/song.dart';
import '../../providers/music_provider.dart';
import '../../screens/cloud_library_screen.dart';
import '../../screens/logic/inbox_flow_mixin.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/guide_target.dart';
import 'noir_art.dart';
import 'noir_icons.dart';
import 'noir_shell.dart';
import 'noir_strings.dart';
import 'noir_style.dart';
import 'noir_widgets.dart';

/// Canciones sin playlist: se eligen varias y se ordenan de una vez.
class NoirInbox extends StatefulWidget {
  const NoirInbox({super.key});

  @override
  State<NoirInbox> createState() => _NoirInboxState();
}

class _NoirInboxState extends State<NoirInbox> with InboxFlowMixin {
  @override
  Future<void> Function(BuildContext context)? get importAudioOverride => null;

  void _toggle(Song song) => setState(() {
        if (!selectedIds.remove(song.id)) selectedIds.add(song.id);
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final hasFolder = context.watch<MusicProvider>().libraryRootUri != null;
    final songs = visibleInboxSongs;
    return NoirBackdrop(
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 620;
          final gutter = wide ? 32.0 : kNoirGutter;
          final word = NoirStrings.inboxWord.of(context);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: CustomScrollView(slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(gutter, wide ? 26 : 22, gutter - 3, 0),
                  sliver: SliverList.list(children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                          child: NoirHeadline(
                              wide ? word.replaceAll('\n', ' ') : word, NoirStrings.inboxAccent.of(context))),
                      GuideTarget(
                        GuideTargetId.inboxImport,
                        child: NoirRound(NoirGlyph.download,
                            key: const Key('inbox_import_audio'), label: l10n.audioImportAction, onTap: importAudioFile),
                      ),
                      const SizedBox(width: 4),
                      GuideTarget(
                        GuideTargetId.inboxRescan,
                        child: scanning
                            ? const SizedBox.square(
                                dimension: 44,
                                child:
                                    Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)))
                            : NoirRound(NoirGlyph.refresh, label: NoirStrings.refresh.of(context), onTap: scanLibrary),
                      ),
                    ]),
                    const SizedBox(height: 9),
                    Text(showingIgnored ? l10n.inboxSubtitleIgnored : l10n.inboxSubtitleLoose,
                        style: noirSans(15, color: NoirColors.soft, height: 1.27)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, children: [
                      if (hasFolder && !inboxLoading) ...[
                        NoirChip(
                            label: l10n.inboxTabActive(inboxSongs.length),
                            selected: !showingIgnored,
                            onTap: () => showIgnoredTab(false)),
                        NoirChip(
                            label: l10n.inboxTabIgnored(ignoredInboxSongs.length),
                            selected: showingIgnored,
                            onTap: () => showIgnoredTab(true)),
                      ],
                      GuideTarget(
                        GuideTargetId.inboxOtherDevices,
                        child: NoirChip(
                            label: l10n.cloudLibInboxRow,
                            selected: false,
                            onTap: () => Navigator.of(context)
                                .push(MaterialPageRoute(builder: (_) => const CloudLibraryScreen()))),
                      ),
                    ]),
                    if (songs.isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: NoirPress(
                          onTap: toggleSelectAll,
                          label: selectedIds.length == songs.length ? l10n.inboxSelectNone : l10n.inboxSelectAll,
                          child: SizedBox(
                            height: 46,
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              _Check(selectedIds.length == songs.length),
                              const SizedBox(width: 12),
                              Text(selectedIds.length == songs.length ? l10n.inboxSelectNone : l10n.inboxSelectAll,
                                  style: noirSans(14, color: NoirColors.soft)),
                            ]),
                          ),
                        ),
                      ),
                  ]),
                ),
                if (inboxLoading)
                  const SliverToBoxAdapter(
                      child: Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())))
                else if (!hasFolder)
                  SliverToBoxAdapter(
                    child: NoirEmpty(
                      title: l10n.inboxNoFolderTitle,
                      body: l10n.inboxNoFolderBody,
                      action: GuideTarget(GuideTargetId.chooseFolder,
                          child:
                              NoirButton(l10n.settingsChooseFolder, glyph: NoirGlyph.folder, onTap: pickLibraryFolder)),
                    ),
                  )
                else if (songs.isEmpty)
                  SliverToBoxAdapter(
                    child: NoirEmpty(
                        title: showingIgnored ? l10n.inboxNoIgnoredTitle : l10n.inboxEmptyTitle,
                        body: showingIgnored ? l10n.inboxNoIgnoredBody : l10n.inboxEmptyBody),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 24),
                    sliver: SliverList.builder(
                      itemCount: songs.length,
                      itemBuilder: (context, i) {
                        final song = songs[i];
                        final on = selectedIds.contains(song.id);
                        return Semantics(
                          checked: on,
                          child: NoirRow(
                            key: ValueKey(song.id),
                            leading: Row(mainAxisSize: MainAxisSize.min, children: [
                              _Check(on),
                              const SizedBox(width: 12),
                              NoirCover(path: song.artPath, seed: song.id, size: 46, radius: 9),
                            ]),
                            title: song.title,
                            subtitle: song.artist,
                            time: song.duration > 0 ? noirClock(Duration(seconds: song.duration)) : null,
                            onTap: () => _toggle(song),
                          ),
                        );
                      },
                    ),
                  ),
              ]),
            ),
            if (selectedIds.isNotEmpty)
              Container(
                decoration: const BoxDecoration(
                    color: Color(0xFF0E090A), border: Border(top: BorderSide(color: NoirColors.line))),
                padding: EdgeInsets.fromLTRB(gutter, 10, gutter, 10),
                child: showingIgnored
                    ? NoirButton(l10n.inboxRestoreButton(selectedIds.length), expand: true, onTap: restoreSelected)
                    : Row(children: [
                        Expanded(
                            child: NoirButton(l10n.inboxIgnoreButton(selectedIds.length),
                                filled: false, onTap: ignoreSelected)),
                        const SizedBox(width: 10),
                        Expanded(
                            flex: 2,
                            child: NoirButton(l10n.inboxAssignButton(selectedIds.length),
                                glyph: NoirGlyph.addToList, onTap: assignSelected)),
                      ]),
              ),
          ]);
        }),
      ),
    );
  }
}

class _Check extends StatelessWidget {
  final bool on;
  const _Check(this.on);

  @override
  Widget build(BuildContext context) => Container(
        width: 22,
        height: 22,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? AppTheme.primary : null,
          border: Border.all(color: on ? AppTheme.primary : NoirColors.faint, width: 1.3),
        ),
        child: on ? NoirIcon(NoirGlyph.check, size: 14, color: AppColors.onPrimary) : null,
      );
}
