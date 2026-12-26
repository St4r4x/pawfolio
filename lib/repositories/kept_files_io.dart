import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'kept_files.dart';

/// In a folder of the app's cache, which Android leaves out of its backups.
class PhoneFiles implements KeptFiles {
  PhoneFiles({this._cache = getTemporaryDirectory});

  final Future<Directory> Function() _cache;

  /// What is still being written has this at the end of its name.
  static const _partial = '.part';

  /// Shared with PDF readers by res/xml/files.xml, one file at a time.
  Future<Directory> get _folder async => Directory('${(await _cache()).path}/documents');

  Future<File> _file(String path) async =>
      File('${(await _folder).path}/${Uri.encodeComponent(path)}');

  @override
  Future<Uint8List?> read(String path) async {
    final file = await _file(path);
    return await file.exists() ? file.readAsBytes() : null;
  }

  @override
  Future<void> write(String path, Uint8List bytes) async {
    final file = await _file(path);
    final partial = File('${file.path}$_partial');
    await partial.create(recursive: true);
    await partial.writeAsBytes(bytes, flush: true);
    await partial.rename(file.path);
  }

  @override
  Future<void> remove(Iterable<String> paths) async {
    for (final path in paths) {
      final file = await _file(path);
      if (await file.exists()) await file.delete();
    }
  }

  @override
  Future<Set<String>> list() async {
    final folder = await _folder;
    if (!await folder.exists()) return const {};
    return {
      await for (final entry in folder.list())
        if (entry is File && !entry.path.endsWith(_partial))
          Uri.decodeComponent(entry.uri.pathSegments.last),
    };
  }

  @override
  Future<String?> locate(String path) async {
    final file = await _file(path);
    return await file.exists() ? file.path : null;
  }

  @override
  Future<void> clear() async {
    final folder = await _folder;
    if (await folder.exists()) await folder.delete(recursive: true);
  }
}
