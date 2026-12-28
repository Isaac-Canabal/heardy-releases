import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/playlist.dart';
import '../providers/music_provider.dart';
import '../services/external_audio_import.dart';
import '../services/incoming_audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/playlist_target_sheet.dart';
import '../theme/app_colors.dart';

/// Lo que expone `DownloadService.importExternalAudio` (con `maxBytes` por defecto).
typedef ExternalAudioImporter = Future<ExternalImportResult> Function({
  required String sourcePath,
  String? playlistId,
  String? originalName,
});

/// Un archivo que devuelve el selector: la ruta puede faltar (plataformas sin ruta).
class PickedAudioFile {
  const PickedAudioFile({required this.path, required this.name});
  final String? path;
  final String name;
}

typedef AudioFilePicker = Future<List<PickedAudioFile>> Function();

enum IncomingDestinationChoice { inbox, playlist }

class IncomingImportOutcome {
  const IncomingImportOutcome(this.name, this.status, {this.isMix = false});
  final String name;
  final ExternalImportStatus status;
  final bool isMix;
}

const List<String> _pickableExtensions = ['m4a', 'mp4', 'mp3'];

Future<List<PickedAudioFile>> _pickWithFilePicker() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: _pickableExtensions,
    allowMultiple: true,
  );
  if (result == null) return const [];
  return [for (final f in result.files) PickedAudioFile(path: f.path, name: f.name)];
}

/// Abre el selector de archivos y devuelve los audios elegidos. En Android el
/// selector entrega una copia en `<caché>/file_picker`, que es de la app y se
/// borra al terminar; en Windows (y en cualquier ruta fuera de esa carpeta) es el
/// archivo del propio usuario y nunca se borra.
Future<List<IncomingAudioItem>> pickAudioFiles({AudioFilePicker? picker, String? tempDirPath, bool? isAndroid}) async {
  final picked = await (picker ?? _pickWithFilePicker)();
  final android = isAndroid ?? Platform.isAndroid;
  final pickerCache = android ? p.join(tempDirPath ?? (await getTemporaryDirectory()).path, 'file_picker') : null;
  return [
    for (final f in picked)
      if (f.path != null)
        IncomingAudioItem(
          name: f.name,
          path: f.path,
          deleteWhenDone: pickerCache != null && p.isWithin(pickerCache, f.path!),
        ),
  ];
}

/// El texto que ve el usuario para cada resultado. Nunca lleva texto de excepciones.
String importStatusMessage(AppLocalizations l10n, ExternalImportStatus status, {bool isMix = false}) {
  return switch (status) {
    ExternalImportStatus.imported => isMix ? l10n.audioImportStatusImportedMix : l10n.audioImportStatusImported,
    ExternalImportStatus.alreadyInLibrary => l10n.audioImportStatusAlreadyInLibrary,
    ExternalImportStatus.libraryNotConfigured => l10n.audioImportStatusLibraryNotConfigured,
    ExternalImportStatus.playlistMissing => l10n.audioImportStatusPlaylistMissing,
    ExternalImportStatus.notFound => l10n.audioImportStatusNotFound,
    ExternalImportStatus.tooLarge => l10n.audioImportStatusTooLarge,
    ExternalImportStatus.unsupportedType => l10n.audioImportStatusUnsupportedType,
    ExternalImportStatus.unreadable => l10n.audioImportStatusUnreadable,
    ExternalImportStatus.failed => l10n.audioImportStatusFailed,
  };
}

String _outcomeLine(AppLocalizations l10n, IncomingImportOutcome o) =>
    '${o.name}: ${importStatusMessage(l10n, o.status, isMix: o.isMix)}';

Future<void> _deleteQuietly(String path) async {
  try {
    final file = File(path);
    if (await file.exists()) await file.delete();
  } catch (e) {
    print('Audio recibido: no se pudo borrar la copia temporal (${e.runtimeType})');
  }
}

/// Elegir la playlist destino con el selector de siempre; `null` si se cancela.
Future<String?> pickPlaylistIdForImport(BuildContext context) async {
  final choice = await pickTargetPlaylist(context, kind: Playlist.kindLocal);
  if (choice == null || !context.mounted) return null;
  return resolveTargetPlaylistId(context, choice);
}

Future<void> _refreshLibrary(BuildContext context, String? playlistId) async {
  final music = context.read<MusicProvider>();
  await music.loadPlaylists();
  if (playlistId != null) {
    await music.loadSongsForPlaylist(playlistId, updateCurrent: music.currentPlaylistId == playlistId);
  }
  await music.refreshInboxCount();
  music.notifyLibraryChanged();
}

/// Importa los audios recibidos (o elegidos a mano) como canciones corrientes de
/// la biblioteca. Pregunta una sola vez adónde van (bandeja o una playlist),
/// importa cada uno con [ExternalAudioImporter] y cuenta qué pasó con cada uno.
/// Las copias temporales que creó la app se borran siempre, también si el
/// usuario cancela. Nada de esto interrumpe la reproducción.
Future<void> runIncomingAudioFlow(
  BuildContext context,
  List<IncomingAudioItem> items, {
  ExternalAudioImporter? importer,
  Future<IncomingDestinationChoice?> Function(BuildContext context, List<String> names)? chooseDestination,
  Future<String?> Function(BuildContext context)? pickPlaylist,
  Future<void> Function(BuildContext context, String? playlistId)? onLibraryChanged,
  Future<void> Function(String path)? deleteFile,
}) async {
  if (items.isEmpty) return;
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final importFile = importer ?? context.read<ExternalAudioImporter>();
  var cleaned = false;
  Future<void> deleteTempCopies() async {
    if (cleaned) return;
    cleaned = true;
    for (final item in items) {
      final path = item.path;
      if (item.deleteWhenDone && path != null) await (deleteFile ?? _deleteQuietly)(path);
    }
  }

  try {
    final outcomes = <IncomingImportOutcome>[
      for (final item in items)
        if (item.failure != null) IncomingImportOutcome(item.name, item.failure!),
    ];
    final pending = [for (final item in items) if (item.path != null) item];
    if (pending.isNotEmpty) {
      final choice = await (chooseDestination ?? showIncomingAudioSheet)(context, [for (final i in pending) i.name]);
      if (choice == null || !context.mounted) return;
      String? playlistId;
      if (choice == IncomingDestinationChoice.playlist) {
        playlistId = await (pickPlaylist ?? pickPlaylistIdForImport)(context);
        if (playlistId == null || !context.mounted) return;
      }
      navigator.push(_ImportProgressRoute());
      try {
        for (final item in pending) {
          outcomes.add(await _importOne(importFile, item, playlistId));
        }
        if (outcomes.any((o) => o.status == ExternalImportStatus.imported || o.status == ExternalImportStatus.alreadyInLibrary)) {
          if (context.mounted) {
            try {
              await (onLibraryChanged ?? _refreshLibrary)(context, playlistId);
            } catch (e) {
              print('Audio recibido: no se pudo refrescar la biblioteca (${e.runtimeType})');
            }
          }
        }
      } finally {
        await deleteTempCopies();
        if (navigator.mounted) navigator.pop();
      }
    }
    if (!context.mounted) return;
    if (outcomes.length == 1) {
      messenger?.showSnackBar(SnackBar(content: Text(_outcomeLine(l10n, outcomes.first))));
    } else {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: Text(l10n.audioImportResultTitle),
          content: SingleChildScrollView(
            child: Column(
              key: const Key('incoming_audio_results'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final o in outcomes)
                  Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_outcomeLine(l10n, o))),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const Key('incoming_audio_results_ok'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.commonAccept),
            ),
          ],
        ),
      );
    }
  } finally {
    await deleteTempCopies();
  }
}

Future<IncomingImportOutcome> _importOne(ExternalAudioImporter importFile, IncomingAudioItem item, String? playlistId) async {
  try {
    final result = await importFile(sourcePath: item.path!, playlistId: playlistId, originalName: item.name);
    return IncomingImportOutcome(item.name, result.status, isMix: result.isMix);
  } catch (e) {
    print('Audio recibido: falló la importación (${e.runtimeType})');
    return IncomingImportOutcome(item.name, ExternalImportStatus.failed);
  }
}

/// Lo que se hace con una tanda de la que no se tiene pantalla: la hoja se
/// abre sobre el navegador raíz. Sin navegador listo no hay dónde preguntar, así
/// que solo se limpian las copias.
Future<void> showIncomingAudioOnNavigator(
  GlobalKey<NavigatorState> navigatorKey,
  List<IncomingAudioItem> items,
) async {
  final overlayContext = navigatorKey.currentState?.overlay?.context;
  if (overlayContext == null || !overlayContext.mounted) {
    print('Audio recibido: no hay navegador listo, se descartan ${items.length} archivos');
    for (final item in items) {
      final path = item.path;
      if (item.deleteWhenDone && path != null) await _deleteQuietly(path);
    }
    return;
  }
  await runIncomingAudioFlow(overlayContext, items);
}

/// "Importar archivo de audio": elegir en el disco y seguir el mismo flujo que
/// lo recibido de otras apps.
Future<void> pickAndImportAudio(
  BuildContext context, {
  AudioFilePicker? picker,
  ExternalAudioImporter? importer,
  Future<IncomingDestinationChoice?> Function(BuildContext context, List<String> names)? chooseDestination,
  Future<String?> Function(BuildContext context)? pickPlaylist,
  Future<void> Function(BuildContext context, String? playlistId)? onLibraryChanged,
  Future<void> Function(String path)? deleteFile,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final List<IncomingAudioItem> items;
  try {
    items = await pickAudioFiles(picker: picker);
  } catch (e) {
    print('Audio recibido: falló el selector de archivos (${e.runtimeType})');
    messenger?.showSnackBar(SnackBar(content: Text(l10n.audioImportPickFailed)));
    return;
  }
  if (items.isEmpty || !context.mounted) return;
  await runIncomingAudioFlow(
    context,
    items,
    importer: importer,
    chooseDestination: chooseDestination,
    pickPlaylist: pickPlaylist,
    onLibraryChanged: onLibraryChanged,
    deleteFile: deleteFile,
  );
}

Future<IncomingDestinationChoice?> showIncomingAudioSheet(BuildContext context, List<String> names) {
  return showModalBottomSheet<IncomingDestinationChoice>(
    context: context,
    backgroundColor: AppTheme.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => IncomingAudioSheet(names: names),
  );
}

/// Muestra qué se recibió y deja elegir entre la bandeja (sin playlist) y una playlist.
class IncomingAudioSheet extends StatelessWidget {
  const IncomingAudioSheet({super.key, required this.names});

  final List<String> names;

  static const int _maxListed = 5;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final listed = names.take(_maxListed).toList();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.audioImportSheetTitle,
              style: TextStyle(color: AppColors.onSurface, fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(l10n.audioImportSheetCount(names.length), style: TextStyle(color: AppColors.ink(0.6))),
            const SizedBox(height: 12),
            for (final name in listed)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(children: [
                  Icon(Icons.audio_file_rounded, color: AppColors.ink70, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.onSurface))),
                ]),
              ),
            if (names.length > listed.length)
              Text(l10n.audioImportSheetMore(names.length - listed.length),
                  style: TextStyle(color: AppColors.ink(0.6))),
            const SizedBox(height: 16),
            ElevatedButton(
              key: const Key('incoming_audio_to_inbox'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: AppColors.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.pop(context, IncomingDestinationChoice.inbox),
              child: Text(l10n.audioImportToInbox),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('incoming_audio_to_playlist'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.onSurface,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.pop(context, IncomingDestinationChoice.playlist),
              child: Text(l10n.audioImportToPlaylist),
            ),
            TextButton(
              key: const Key('incoming_audio_cancel'),
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.commonCancel),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cortina modal con un indicador mientras se copian los archivos a la biblioteca.
class _ImportProgressRoute extends PopupRoute<void> {
  @override
  Color? get barrierColor => Colors.black54;

  @override
  bool get barrierDismissible => false;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 150);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) {
    return PopScope(
      canPop: false,
      child: const Center(
        child: CircularProgressIndicator(key: Key('incoming_audio_progress')),
      ),
    );
  }
}
