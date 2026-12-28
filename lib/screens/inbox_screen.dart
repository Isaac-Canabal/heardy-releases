import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/song.dart';
import '../providers/music_provider.dart';
import '../theme/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../widgets/max_width_center.dart';
import '../widgets/mini_player.dart';
import 'cloud_library_screen.dart';
import 'incoming_audio_flow.dart';
import '../models/guide.dart';
import '../widgets/guide_target.dart';
import '../theme/app_colors.dart';
import 'logic/inbox_flow_mixin.dart';

/// Batch triage for songs imported loose in the library root, with no
/// playlist assigned yet (D6). Never a per-song dialog — select as many as
/// you like, then assign or ignore them all at once.
class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key, this.importAudio});

  /// "Importar archivo de audio". Por defecto, el selector de archivos y el
  /// flujo de audio recibido ([pickAndImportAudio]).
  final Future<void> Function(BuildContext context)? importAudio;

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> with InboxFlowMixin {
  @override
  Future<void> Function(BuildContext context)? get importAudioOverride => widget.importAudio;


  @override
  Widget build(BuildContext context) {
    final hasSelection = selectedIds.isNotEmpty;
    final libraryRootUri = context.watch<MusicProvider>().libraryRootUri;
    final l10n = AppLocalizations.of(context)!;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(kScreenGutter, 12, kScreenGutter, 0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.inboxTitle,
                        style: TextStyle(
                          color: AppColors.onSurface,
                          fontFamily: AppTheme.displayFont, fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      if (visibleInboxSongs.isNotEmpty)
                        Text(
                          showingIgnored
                              ? l10n.inboxSubtitleIgnored
                              : l10n.inboxSubtitleLoose,
                          style: TextStyle(
                            color: AppColors.ink(0.5),
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ),
                GuideTarget(GuideTargetId.inboxImport, child: _CircleIconButton(
                  key: const Key('inbox_import_audio'),
                  tooltip: l10n.audioImportAction,
                  icon: Icons.file_open_rounded,
                  onTap: importAudioFile,
                )),
                const SizedBox(width: 8),
                GuideTarget(GuideTargetId.inboxRescan, child: _CircleIconButton(
                  icon: Icons.refresh_rounded,
                  loading: scanning,
                  onTap: scanning ? null : scanLibrary,
                )),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(kScreenGutter, 8, kScreenGutter, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: GuideTarget(GuideTargetId.inboxOtherDevices, child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.ink70),
                icon: const Icon(Icons.devices_rounded, size: 18),
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const CloudLibraryScreen())),
                label: Text(l10n.cloudLibInboxRow),
              )),
            ),
          ),
          if (libraryRootUri != null && !inboxLoading)
            Padding(
              padding: const EdgeInsets.fromLTRB(kScreenGutter, 14, kScreenGutter, 0),
              child: Row(
                children: [
                  ChoiceChip(
                    label: Text(l10n.inboxTabActive(inboxSongs.length)),
                    selected: !showingIgnored,
                    onSelected: (_) => showIgnoredTab(false),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(l10n.inboxTabIgnored(ignoredInboxSongs.length)),
                    selected: showingIgnored,
                    onSelected: (_) => showIgnoredTab(true),
                  ),
                ],
              ),
            ),
          if (visibleInboxSongs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(kScreenGutter, 12, kScreenGutter, 0),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: toggleSelectAll,
                    icon: Icon(
                      selectedIds.length == visibleInboxSongs.length
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded,
                      size: 18,
                    ),
                    label: Text(
                      selectedIds.length == visibleInboxSongs.length
                          ? l10n.inboxSelectNone
                          : l10n.inboxSelectAll,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    showingIgnored
                        ? l10n.inboxCountIgnoredSuffix(visibleInboxSongs.length)
                        : l10n.inboxCountUnassignedSuffix(visibleInboxSongs.length),
                    style: TextStyle(
                      color: AppColors.ink(0.5),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: inboxLoading
                ? const Center(child: CircularProgressIndicator())
                : libraryRootUri == null
                ? _buildNoFolderState()
                : visibleInboxSongs.isEmpty
                ? (showingIgnored ? _buildNoIgnoredState() : _buildEmptyState())
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      8,
                      16,
                      hasSelection ? 100 : 90,
                    ),
                    itemCount: visibleInboxSongs.length,
                    itemBuilder: (context, index) {
                      final song = visibleInboxSongs[index];
                      final selected = selectedIds.contains(song.id);
                      return _InboxSongRow(
                        song: song,
                        selected: selected,
                        onTap: () => setState(() {
                          if (selected) {
                            selectedIds.remove(song.id);
                          } else {
                            selectedIds.add(song.id);
                          }
                        }),
                      );
                    },
                  ),
          ),
          if (hasSelection)
            Container(
              padding: const EdgeInsets.fromLTRB(kScreenGutter, 12, kScreenGutter, 16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadow.withValues(alpha: 0.3),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: showingIgnored
                    ? SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: AppColors.onPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.restore_rounded, size: 18),
                          label: Text(
                            l10n.inboxRestoreButton(selectedIds.length),
                          ),
                          onPressed: restoreSelected,
                        ),
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.onSurface,
                                side: BorderSide(
                                  color: AppColors.ink(0.3),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(
                                Icons.visibility_off_rounded,
                                size: 18,
                              ),
                              label: Text(
                                l10n.inboxIgnoreButton(selectedIds.length),
                              ),
                              onPressed: ignoreSelected,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primary,
                                foregroundColor: AppColors.onPrimary,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(
                                Icons.playlist_add_rounded,
                                size: 18,
                              ),
                              label: Text(
                                l10n.inboxAssignButton(selectedIds.length),
                              ),
                              onPressed: assignSelected,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          if (hasSelection) const MiniPlayerInset(),
        ],
      ),
    );
  }

  Widget _buildNoFolderState() {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.folder_off_rounded,
              size: 56,
              color: AppColors.ink(0.3),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.inboxNoFolderTitle,
              style: TextStyle(
                color: AppColors.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.inboxNoFolderBody,
              style: TextStyle(
                color: AppColors.ink(0.5),
                fontSize: 13,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            GuideTarget(GuideTargetId.chooseFolder, child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: AppColors.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.folder_rounded, size: 18),
              label: Text(l10n.settingsChooseFolder),
              onPressed: pickLibraryFolder,
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inbox_rounded,
              size: 56,
              color: AppColors.ink(0.3),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.inboxEmptyTitle,
              style: TextStyle(
                color: AppColors.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.inboxEmptyBody,
              style: TextStyle(
                color: AppColors.ink(0.5),
                fontSize: 13,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoIgnoredState() {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.visibility_off_rounded,
              size: 56,
              color: AppColors.ink(0.3),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.inboxNoIgnoredTitle,
              style: TextStyle(
                color: AppColors.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.inboxNoIgnoredBody,
              style: TextStyle(
                color: AppColors.ink(0.5),
                fontSize: 13,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _InboxSongRow extends StatelessWidget {
  final Song song;
  final bool selected;
  final VoidCallback onTap;

  const _InboxSongRow({
    required this.song,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? AppTheme.primary.withValues(alpha: 0.25)
            : AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Checkbox(
                  value: selected,
                  onChanged: (_) => onTap(),
                  activeColor: AppTheme.primary,
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: _buildArt(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.ink(0.55),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildArt() {
    if (song.artPath.isNotEmpty) {
      final file = File(song.artPath);
      if (file.existsSync()) {
        return Image.file(file, width: 44, height: 44, fit: BoxFit.cover);
      }
    }
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        gradient: AppTheme.gradientForTitle(song.title),
      ),
      child: const Icon(
        Icons.music_note_rounded,
        color: Colors.white70,
        size: 20,
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final bool loading;
  final String? tooltip;

  const _CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.loading = false,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: AppTheme.primary,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: loading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.onPrimary,
                    ),
                  )
                : Icon(icon, color: AppColors.onPrimary, size: 22),
          ),
        ),
      ),
    );
  }
}
