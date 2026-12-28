import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/music_provider.dart';
import '../../screens/cloud_library_screen.dart';
import '../../screens/logic/inbox_flow_mixin.dart';
import '../../widgets/guide_target.dart';
import '../skin_page.dart';
import 'bastidor_strings.dart';
import 'folder_page.dart';
import 'rack_kit.dart';
import 'rack_look.dart';
import 'rack_now.dart';

/// Las canciones que aún no están en una carpeta.
class InboxPage extends StatefulWidget {
  const InboxPage({super.key});

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> with InboxFlowMixin {
  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final p = look.paint;
    final l10n = AppLocalizations.of(context)!;
    final hasFolder = context.select<MusicProvider, bool>((m) => m.libraryRootUri != null);
    final shell = SkinShellScope.maybeOf(context);
    final songs = visibleInboxSongs;
    final all = songs.isNotEmpty && selectedIds.length == songs.length;
    Widget notice(IconData icon, String title, String body, [List<Widget> actions = const []]) => SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: look.margin),
          sliver: SliverToBoxAdapter(child: RackNotice(icon: icon, title: title, body: body, actions: actions)),
        );
    return SafeArea(
      bottom: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RackHeader(
          title: BastidorStrings.inbox.of(context),
          leading:
              shell == null || shell.isDesktop ? null : RackBack(onPressed: () => shell.selectPage(SkinPage.home)),
          actions: [
            GuideTarget(
              GuideTargetId.inboxImport,
              child: RackKey(
                key: const Key('inbox_import_audio'),
                icon: Icons.file_open_sharp,
                tooltip: l10n.audioImportAction,
                padding: EdgeInsets.zero,
                onPressed: importAudioFile,
              ),
            ),
            GuideTarget(
              GuideTargetId.inboxRescan,
              child: RackKey(
                key: const Key('bastidor_rescan'),
                icon: Icons.refresh_sharp,
                tooltip: BastidorStrings.rescan.of(context),
                padding: EdgeInsets.zero,
                face: scanning
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : null,
                onPressed: scanning ? null : scanLibrary,
              ),
            ),
          ],
        ),
        Expanded(
          child: CustomScrollView(slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(look.margin, 0, look.margin, look.gap),
              sliver: SliverToBoxAdapter(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (hasFolder && !inboxLoading) ...[
                    RackChoice<bool>(
                      items: [
                        (false, l10n.inboxTabActive(inboxSongs.length)),
                        (true, l10n.inboxTabIgnored(ignoredInboxSongs.length)),
                      ],
                      selected: showingIgnored,
                      onSelected: showIgnoredTab,
                    ),
                    const SizedBox(height: 6),
                  ],
                  Row(children: [
                    Expanded(
                      child: GuideTarget(
                        GuideTargetId.inboxOtherDevices,
                        child: RackKey(
                          icon: Icons.devices_sharp,
                          label: l10n.cloudLibInboxRow,
                          height: 44,
                          onPressed: () => Navigator.of(context)
                              .push(MaterialPageRoute<void>(builder: (_) => const CloudLibraryScreen())),
                        ),
                      ),
                    ),
                    if (songs.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      RackKey(
                        key: const Key('bastidor_select_all'),
                        icon: all ? Icons.deselect_sharp : Icons.select_all_sharp,
                        tooltip: all ? l10n.inboxSelectNone : l10n.inboxSelectAll,
                        height: 44,
                        on: all,
                        onPressed: toggleSelectAll,
                      ),
                    ],
                  ]),
                ]),
              ),
            ),
            if (inboxLoading)
              const SliverToBoxAdapter(
                child: Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
              )
            else if (!hasFolder)
              notice(Icons.folder_off_sharp, l10n.inboxNoFolderTitle, l10n.inboxNoFolderBody, [
                GuideTarget(
                  GuideTargetId.chooseFolder,
                  child: RackKey(
                    icon: Icons.folder_sharp,
                    label: l10n.settingsChooseFolder,
                    primary: true,
                    onPressed: pickLibraryFolder,
                  ),
                ),
              ])
            else if (songs.isEmpty)
              showingIgnored
                  ? notice(Icons.visibility_off_sharp, l10n.inboxNoIgnoredTitle, l10n.inboxNoIgnoredBody)
                  : notice(Icons.inbox_sharp, l10n.inboxEmptyTitle, l10n.inboxEmptyBody)
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(look.margin, 0, look.margin, 16),
                sliver: SliverList.builder(
                  itemCount: songs.length,
                  itemBuilder: (context, i) => Padding(
                    padding: EdgeInsets.only(bottom: look.gap / 2),
                    child: SongRow(
                      title: songs[i].title,
                      artist: songs[i].artist,
                      seconds: songs[i].duration,
                      coverPath: songs[i].artPath,
                      checked: selectedIds.contains(songs[i].id),
                      onTap: () => setState(() {
                        if (!selectedIds.remove(songs[i].id)) selectedIds.add(songs[i].id);
                      }),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        if (selectedIds.isNotEmpty)
          ColoredBox(
            color: p.well,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: look.margin, vertical: 8),
              child: Row(children: [
                if (showingIgnored)
                  Expanded(
                    child: RackKey(
                      icon: Icons.restore_sharp,
                      label: l10n.inboxRestoreButton(selectedIds.length),
                      primary: true,
                      height: 50,
                      onPressed: restoreSelected,
                    ),
                  )
                else ...[
                  Expanded(
                    flex: 2,
                    child: RackKey(
                      label: l10n.inboxIgnoreButton(selectedIds.length),
                      onWell: true,
                      height: 50,
                      onPressed: ignoreSelected,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 3,
                    child: RackKey(
                      key: const Key('bastidor_assign'),
                      icon: Icons.create_new_folder_sharp,
                      label: l10n.inboxAssignButton(selectedIds.length),
                      primary: true,
                      height: 50,
                      onPressed: assignSelected,
                    ),
                  ),
                ],
              ]),
            ),
          ),
      ]),
    );
  }
}
