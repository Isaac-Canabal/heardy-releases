import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/music_provider.dart';
import '../../screens/cloud_library_screen.dart';
import '../../screens/logic/inbox_flow_mixin.dart';
import '../../services/remote_track_actions.dart' show formatTrackDuration;
import '../../widgets/guide_target.dart';
import '../skin_page.dart';
import 'gota_icons.dart';
import 'gota_palette.dart';
import 'gota_strings.dart';
import 'gota_widgets.dart';

/// Canciones sin playlist: se marcan y se reparten de una vez.
class GotaInbox extends StatefulWidget {
  const GotaInbox({super.key});

  @override
  State<GotaInbox> createState() => _GotaInboxState();
}

class _GotaInboxState extends State<GotaInbox> with InboxFlowMixin {
  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    final folder = context.select<MusicProvider, String?>((m) => m.libraryRootUri);
    final shell = SkinShellScope.maybeOf(context);
    final songs = visibleInboxSongs;
    final all = songs.isNotEmpty && selectedIds.length == songs.length;

    Widget body;
    if (inboxLoading) {
      body = SliverFillRemaining(
          hasScrollBody: false, child: Center(child: CircularProgressIndicator(color: tones.mark)));
    } else if (folder == null) {
      body = SliverToBoxAdapter(
        child: GotaEmpty(
          title: l10n.inboxNoFolderTitle,
          body: l10n.inboxNoFolderBody,
          action: GuideTarget(
            GuideTargetId.chooseFolder,
            child: GotaPill(l10n.settingsChooseFolder,
                key: const Key('gota_inbox_folder'), icon: GotaIcons.folder, accent: true, onTap: pickLibraryFolder),
          ),
        ),
      );
    } else if (songs.isEmpty) {
      body = SliverToBoxAdapter(
        child: showingIgnored
            ? GotaEmpty(title: l10n.inboxNoIgnoredTitle, body: l10n.inboxNoIgnoredBody)
            : GotaEmpty(title: GotaStrings.inPlace.of(context), body: l10n.inboxEmptyBody),
      );
    } else {
      body = SliverList.builder(
        itemCount: songs.length,
        itemBuilder: (context, i) {
          final song = songs[i];
          final selected = selectedIds.contains(song.id);
          return _Wide(
            child: GotaRow(
              key: ValueKey(song.id),
              leading: SizedBox.square(
                dimension: 48,
                child: selected
                    ? DecoratedBox(
                        decoration: BoxDecoration(shape: BoxShape.circle, color: tones.accent),
                        child: Center(child: GotaIcon(GotaIcons.check, color: tones.onAccent)),
                      )
                    : GotaCover(seed: song.id, artPath: song.artPath, size: 48),
              ),
              title: song.title,
              subtitle: song.artist,
              time: song.duration > 0 ? formatTrackDuration(song.duration) : null,
              active: selected,
              onTap: () => setState(() {
                if (!selectedIds.remove(song.id)) selectedIds.add(song.id);
              }),
            ),
          );
        },
      );
    }

    return GotaStatusBar(
      onDark: false,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GotaPageHeader(
                          title: l10n.inboxTitle,
                          onBack: shell == null || shell.isDesktop ? null : () => shell.selectPage(SkinPage.home),
                          actions: [
                            GuideTarget(
                              GuideTargetId.inboxImport,
                              child: GotaRound(GotaIcons.add,
                                  key: const Key('inbox_import_audio'),
                                  label: l10n.audioImportAction,
                                  onTap: importAudioFile),
                            ),
                            GuideTarget(
                              GuideTargetId.inboxRescan,
                              child: scanning
                                  ? SizedBox.square(
                                      dimension: 48,
                                      child: Padding(
                                          padding: const EdgeInsets.all(13),
                                          child: CircularProgressIndicator(strokeWidth: 3, color: tones.mark)))
                                  : GotaRound(GotaIcons.refresh,
                                      key: const Key('gota_rescan'),
                                      label: GotaStrings.rescan.of(context),
                                      onTap: scanLibrary),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (folder != null && !inboxLoading) ...[
                                GotaPill(l10n.inboxTabActive(inboxSongs.length),
                                    selected: !showingIgnored, onTap: () => showIgnoredTab(false)),
                                GotaPill(l10n.inboxTabIgnored(ignoredInboxSongs.length),
                                    selected: showingIgnored, onTap: () => showIgnoredTab(true)),
                              ],
                              GuideTarget(
                                GuideTargetId.inboxOtherDevices,
                                child: GotaPill(l10n.cloudLibInboxRow,
                                    icon: GotaIcons.download,
                                    onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(builder: (_) => const CloudLibraryScreen()))),
                              ),
                              if (songs.isNotEmpty)
                                GotaPill(all ? l10n.inboxSelectNone : l10n.inboxSelectAll,
                                    icon: all ? GotaIcons.close : GotaIcons.check, onTap: toggleSelectAll),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  body,
                  const SliverToBoxAdapter(child: SizedBox(height: 28)),
                ],
              ),
            ),
            if (selectedIds.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: BoxDecoration(
                  color: tones.paper,
                  border: Border(top: BorderSide(color: tones.line, width: 1.8)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: showingIgnored
                      ? [
                          GotaPill(l10n.inboxRestoreButton(selectedIds.length),
                              icon: GotaIcons.refresh, accent: true, onTap: restoreSelected)
                        ]
                      : [
                          GotaPill(l10n.inboxIgnoreButton(selectedIds.length), onTap: ignoreSelected),
                          GotaPill(l10n.inboxAssignButton(selectedIds.length),
                              key: const Key('gota_assign'),
                              icon: GotaIcons.playlistAdd,
                              accent: true,
                              onTap: assignSelected),
                        ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Wide extends StatelessWidget {
  const _Wide({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: child));
}
