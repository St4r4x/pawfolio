import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart';

import 'kept_files.dart';

const _name = 'pawfolio-documents';

/// In the browser's own store for files. The page's worker leaves it alone, see
/// web/service_worker.js.
class PhoneFiles implements KeptFiles {
  PhoneFiles();

  Future<Cache> get _cache => window.caches.open(_name).toDart;

  /// It files everything by address. These lead nowhere.
  static String _address(String path) =>
      '${window.location.origin}/documents/${Uri.encodeComponent(path)}';

  @override
  Future<Uint8List?> read(String path) async {
    final file = await (await _cache).match(_address(path).toJS).toDart;
    return file == null ? null : (await file.arrayBuffer().toDart).toDart.asUint8List();
  }

  @override
  Future<void> write(String path, Uint8List bytes) async {
    await (await _cache).put(_address(path).toJS, Response(bytes.toJS)).toDart;
  }

  @override
  Future<void> remove(Iterable<String> paths) async {
    final cache = await _cache;
    for (final path in paths) {
      await cache.delete(_address(path).toJS).toDart;
    }
  }

  @override
  Future<Set<String>> list() async => {
    for (final request in (await (await _cache).keys().toDart).toDart)
      Uri.parse(request.url).pathSegments.last,
  };

  @override
  Future<String?> locate(String path) async => null;

  @override
  Future<void> clear() async {
    await window.caches.delete(_name).toDart;
  }
}
