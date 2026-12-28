import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../models/playlist.dart';
import '../../models/song.dart';
import '../../providers/music_provider.dart';
import '../../services/database_helper.dart';
import '../../services/playlist_filter_logic.dart';
import '../../services/storage_service.dart';
import '../../services/library_scan_service.dart';
import '../../theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/max_width_center.dart';
import '../../services/friendly_error.dart';
import '../incoming_audio_flow.dart';
import '../../theme/app_colors.dart';

/// La bandeja sin su aspecto: qué hay, qué está marcado, escanear, asignar,
/// ignorar y recuperar.
mixin InboxFlowMixin<W extends StatefulWidget> on State<W> {
  /// Sustituye al selector de archivos en pruebas.
  Future<void> Function(BuildContext context)? get importAudioOverride => null;

  final _storageService = StorageService();
  List<Song> inboxSongs = [];
  List<Song> ignoredInboxSongs = [];
  final Set<String> selectedIds = {};
  bool inboxLoading = true;
  bool scanning = false;
  bool showingIgnored = false;

  List<Song> get visibleInboxSongs => showingIgnored ? ignoredInboxSongs : inboxSongs;

  @override
  void initState() {
    super.initState();
    loadInbox();
  }

  Future<void> loadInbox() async {
    setState(() => inboxLoading = true);
    final songs = await DatabaseHelper.instance.getInboxSongs();
    final ignored = await DatabaseHelper.instance.getIgnoredSongs();
    if (!mounted) return;
    setState(() {
      inboxSongs = songs;
      ignoredInboxSongs = ignored;
      selectedIds.removeWhere((id) => !visibleInboxSongs.any((s) => s.id == id));
      inboxLoading = false;
    });
  }

  Future<void> importAudioFile() async {
    final import = importAudioOverride;
    if (import != null) {
      await import(context);
    } else {
      await pickAndImportAudio(context);
    }
    if (mounted) await loadInbox();
  }

  void showIgnoredTab(bool showIgnored) {
    setState(() {
      showingIgnored = showIgnored;
      selectedIds.clear();
    });
  }

  Future<void> pickLibraryFolder() async {
    try {
      final rootUri = await _storageService.pickLibraryRoot();
      if (!mounted || rootUri == null) return;
      context.read<MusicProvider>().setLibraryRootUri(rootUri);
    } catch (e) {
      if (!mounted) return;
      showInboxSnack(
        AppLocalizations.of(context)!.settingsFolderPickError(
          localizedErrorReport(AppLocalizations.of(context)!, e, area: 'FS'),
        ),
        isError: true,
      );
    }
  }

  Future<void> scanLibrary() async {
    final rootUri = context.read<MusicProvider>().libraryRootUri;
    if (rootUri == null) {
      await pickLibraryFolder();
      return;
    }

    setState(() => scanning = true);
    try {
      final result = await LibraryScanService().scan(rootUri);
      final musicProvider = context.read<MusicProvider>();
      await musicProvider.loadPlaylists();
      await musicProvider.refreshInboxCount();
      musicProvider.notifyLibraryChanged();
      await loadInbox();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      showInboxSnack(
        l10n.inboxScanSummaryBase(
              result.inserted,
              result.moved,
              result.updated,
              result.unchanged,
            ) +
            (result.missing > 0
                ? l10n.inboxScanMissingSuffix(result.missing)
                : ''),
      );
    } on LibraryRootUnavailableException {
      // The scanner already tombstoned every previously-imported song
      // (same mechanism as a normal missing file) before this was thrown —
      // just forget the dead root so the picker becomes the obvious next
      // step, instead of every future scan repeating this same failure.
      await _storageService.clearLibraryRootUri();
      if (!mounted) return;
      context.read<MusicProvider>().setLibraryRootUri(null);
      await context.read<MusicProvider>().refreshInboxCount();
      await loadInbox();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.inboxRootUnavailable),
          backgroundColor: Colors.red.withValues(alpha: 0.8),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: l10n.settingsChooseFolder,
            onPressed: pickLibraryFolder,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showInboxSnack(
        AppLocalizations.of(context)!.inboxScanError(
          localizedErrorReport(AppLocalizations.of(context)!, e, area: 'FS'),
        ),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => scanning = false);
    }
  }

  void showInboxSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.withValues(alpha: 0.8) : null,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void toggleSelectAll() {
    setState(() {
      if (selectedIds.length == visibleInboxSongs.length) {
        selectedIds.clear();
      } else {
        selectedIds
          ..clear()
          ..addAll(visibleInboxSongs.map((s) => s.id));
      }
    });
  }

  Future<void> ignoreSelected() async {
    final ids = selectedIds.toList();
    await DatabaseHelper.instance.ignoreSongsFromInbox(ids);
    if (!mounted) return;
    setState(() => selectedIds.clear());
    await loadInbox();
    if (!mounted) return;
    await context.read<MusicProvider>().refreshInboxCount();
    if (!mounted) return;
    showInboxSnack(
      AppLocalizations.of(context)!.inboxIgnoredCountSnack(ids.length),
    );
  }

  /// Reverses [ignoreSelected] — a dismiss must never be a dead end.
  Future<void> restoreSelected() async {
    final ids = selectedIds.toList();
    await DatabaseHelper.instance.unignoreSongsFromInbox(ids);
    if (!mounted) return;
    setState(() => selectedIds.clear());
    await loadInbox();
    if (!mounted) return;
    await context.read<MusicProvider>().refreshInboxCount();
    if (!mounted) return;
    showInboxSnack(
      AppLocalizations.of(context)!.inboxRestoredCountSnack(ids.length),
    );
  }

  Future<void> assignSelected() async {
    final musicProvider = context.read<MusicProvider>();
    final result = await showModalBottomSheet<_AssignResult>(
      context: context,
      backgroundColor: AppTheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) =>
          _AssignToPlaylistsSheet(
            playlists: playlistsOfKind(
              musicProvider.playlists,
              Playlist.kindLocal,
            ),
          ),
    );
    if (result == null || !mounted) return;

    var playlistIds = result.playlistIds;
    if (result.newPlaylistName != null && result.newPlaylistName!.isNotEmpty) {
      final newId = const Uuid().v4();
      await DatabaseHelper.instance.insertPlaylist(
        Playlist(
          id: newId,
          name: result.newPlaylistName!,
          creationDate: DateTime.now(),
        ),
      );
      playlistIds = [...playlistIds, newId];
    }
    if (playlistIds.isEmpty) return;

    final ids = selectedIds.toList();
    await DatabaseHelper.instance.assignSongsToPlaylists(ids, playlistIds);
    // Un solo archivo físico: va a la carpeta de la primera playlist elegida.
    await musicProvider.placeSongsInPlaylistFolder(ids, playlistIds.first);
    if (!mounted) return;
    setState(() => selectedIds.clear());
    await musicProvider.loadPlaylists();
    await musicProvider.refreshInboxCount();
    await loadInbox();
    if (!mounted) return;
    showInboxSnack(
      AppLocalizations.of(context)!.inboxAssignedCountSnack(ids.length),
    );
  }
}

class _AssignResult {
  final List<String> playlistIds;
  final String? newPlaylistName;
  const _AssignResult(this.playlistIds, this.newPlaylistName);
}

class _AssignToPlaylistsSheet extends StatefulWidget {
  final List<Playlist> playlists;
  const _AssignToPlaylistsSheet({required this.playlists});

  @override
  State<_AssignToPlaylistsSheet> createState() =>
      _AssignToPlaylistsSheetState();
}

class _AssignToPlaylistsSheetState extends State<_AssignToPlaylistsSheet> {
  final Set<String> _selected = {};
  final _newPlaylistController = TextEditingController();

  @override
  void dispose() {
    _newPlaylistController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final newName = _newPlaylistController.text.trim();
    final canConfirm = _selected.isNotEmpty || newName.isNotEmpty;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        // Ver el mismo comentario en PlaylistTargetSheet: sin un alto máximo
        // explícito acá, muchas playlists hacen que el `ListView(shrinkWrap:
        // true)` de abajo recalcule su alto intrínseco a mitad de la
        // animación de apertura del sheet, y éste "salta" al fondo en vez de
        // terminar de deslizarse hacia arriba.
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.75,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(kScreenGutter, 20, kScreenGutter, 8),
                child: Text(
                  l10n.inboxAssignSheetTitle,
                  style: TextStyle(
                    color: AppColors.onPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (widget.playlists.isNotEmpty)
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: widget.playlists.map((playlist) {
                      final checked = _selected.contains(playlist.id);
                      return CheckboxListTile(
                        value: checked,
                        onChanged: (_) => setState(() {
                          checked
                              ? _selected.remove(playlist.id)
                              : _selected.add(playlist.id);
                        }),
                        activeColor: AppTheme.primary,
                        title: Text(
                          playlist.name,
                          style: TextStyle(color: AppColors.onSurface),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(kScreenGutter, 8, kScreenGutter, 0),
                child: TextField(
                  controller: _newPlaylistController,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: AppColors.onPrimary),
                  decoration: InputDecoration(
                    hintText: l10n.commonCreateNewPlaylistHint,
                    prefixIcon: const Icon(Icons.add_rounded),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: AppColors.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: canConfirm
                        ? () => Navigator.pop(
                            context,
                            _AssignResult(
                              _selected.toList(),
                              newName.isEmpty ? null : newName,
                            ),
                          )
                        : null,
                    child: Text(l10n.commonConfirm),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

