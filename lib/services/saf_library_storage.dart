import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';
import 'package:saf_util/saf_util_platform_interface.dart';

import 'library_storage.dart';

LibraryEntry _fromSaf(SafDocumentFile f) => LibraryEntry(
      uri: f.uri,
      name: f.name,
      isDir: f.isDir,
      length: f.length,
      lastModified: f.lastModified,
    );

/// Envuelve `saf_util`/`saf_stream` sin cambiar su comportamiento — es
/// literalmente el código que ya existía en cada servicio, movido acá. Los
/// tests siguen faseando `SafUtilPlatform.instance`/`SafStreamPlatform.instance`
/// (ver `test/fake_saf.dart`), así que esta capa es transparente para ellos.
class SafLibraryStorage implements LibraryStorage {
  final SafUtil _safUtil = SafUtil();
  final SafStream _safStream = SafStream();
  final Future<Directory> Function() _tempDirProvider;

  /// [tempDirProvider] sólo se usa para el respaldo de [moveFile] (copia
  /// temporal cuando el proveedor no sabe mover); los tests lo inyectan.
  SafLibraryStorage({Future<Directory> Function()? tempDirProvider})
      : _tempDirProvider = tempDirProvider ?? getTemporaryDirectory;

  @override
  Future<LibraryEntry?> pickDirectory() async {
    final picked = await _safUtil.pickDirectory(
      writePermission: true,
      persistablePermission: true,
    );
    return picked == null ? null : _fromSaf(picked);
  }

  @override
  Future<List<LibraryEntry>> list(String uri) async =>
      (await _safUtil.list(uri)).map(_fromSaf).toList();

  @override
  Future<LibraryEntry?> child(String parentUri, String name) async {
    final child = await _safUtil.child(parentUri, [name]);
    return child == null ? null : _fromSaf(child);
  }

  @override
  Future<LibraryEntry> mkdirp(String uri, String name) async =>
      _fromSaf(await _safUtil.mkdirp(uri, [name]));

  @override
  Future<bool> exists(String uri, {required bool isDir}) =>
      _safUtil.exists(uri, isDir);

  @override
  Future<LibraryEntry?> stat(String uri, {required bool isDir}) async {
    final s = await _safUtil.stat(uri, isDir);
    return s == null ? null : _fromSaf(s);
  }

  @override
  Future<void> delete(String uri, {required bool isDir}) =>
      _safUtil.delete(uri, isDir);

  @override
  Future<bool> hasPersistedPermission(
    String uri, {
    bool checkRead = true,
    bool checkWrite = false,
  }) =>
      _safUtil.hasPersistedPermission(
        uri,
        checkRead: checkRead,
        checkWrite: checkWrite,
      );

  @override
  Future<Uint8List> readFileBytes(String uri, {int? start, int? count}) =>
      _safStream.readFileBytes(uri, start: start, count: count);

  @override
  Future<void> copyToLocalFile(String uri, String destPath) =>
      _safStream.copyToLocalFile(uri, destPath);

  @override
  Future<NewLibraryFile> writeFileBytes(
    String treeUri,
    String fileName,
    String mime,
    Uint8List data, {
    bool overwrite = false,
  }) async {
    final r = await _safStream.writeFileBytes(
      treeUri,
      fileName,
      mime,
      data,
      overwrite: overwrite,
    );
    return NewLibraryFile(uri: r.uri.toString(), name: r.fileName ?? fileName);
  }

  @override
  Future<NewLibraryFile> pasteLocalFile(
    String srcPath,
    String treeUri,
    String fileName,
    String mime,
  ) async {
    final r = await _safStream.pasteLocalFile(srcPath, treeUri, fileName, mime);
    return NewLibraryFile(uri: r.uri.toString(), name: r.fileName ?? fileName);
  }

  @override
  Future<NewLibraryFile> moveFile({
    required String uri,
    required String name,
    required String parentUri,
    required String destDirUri,
  }) async {
    if (parentUri == destDirUri) return NewLibraryFile(uri: uri, name: name);
    final source = await _safUtil.stat(uri, false);
    if (source == null) {
      throw StateError('El archivo a mover ya no existe');
    }

    // `moveDocument` falla (o no existe) en muchos proveedores y, ante una
    // colisión de nombre, tampoco renombra: en esos casos se copia.
    final collides = await _safUtil.child(destDirUri, [name]) != null;
    if (!collides) {
      try {
        final moved = await _safUtil.moveTo(uri, false, parentUri, destDirUri);
        final check = await _safUtil.stat(moved.uri, false);
        if (check == null || check.length != source.length) {
          throw StateError('El archivo movido no coincide con el original');
        }
        return NewLibraryFile(uri: moved.uri, name: moved.name);
      } catch (e) {
        // Si el origen ya no está no hay nada que copiar: es un fallo real.
        if (!await _safUtil.exists(uri, false)) rethrow;
      }
    }
    return _copyVerifyDelete(source, name, destDirUri);
  }

  Future<NewLibraryFile> _copyVerifyDelete(
    SafDocumentFile source,
    String name,
    String destDirUri,
  ) async {
    final tempDir = await _tempDirProvider();
    final temp = File('${tempDir.path}/heardy_move_${DateTime.now().microsecondsSinceEpoch}');
    NewLibraryFile? copy;
    try {
      await _safStream.copyToLocalFile(source.uri, temp.path);
      copy = await pasteLocalFile(temp.path, destDirUri, name, _mimeFor(name));
      final check = await _safUtil.stat(copy.uri, false);
      if (check == null || check.length != source.length) {
        throw StateError('La copia no coincide con el original');
      }
      await _safUtil.delete(source.uri, false);
      return copy;
    } catch (_) {
      // El origen sigue intacto; sólo se deshace la copia propia.
      if (copy != null) {
        try {
          await _safUtil.delete(copy.uri, false);
        } catch (_) {}
      }
      rethrow;
    } finally {
      try {
        if (await temp.exists()) await temp.delete();
      } catch (_) {}
    }
  }

  static String _mimeFor(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.mp3')) return 'audio/mpeg';
    return 'audio/mp4';
  }
}
