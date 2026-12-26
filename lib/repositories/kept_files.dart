import 'package:flutter/foundation.dart';

import 'kept_files_io.dart' if (dart.library.js_interop) 'kept_files_web.dart' as platform;

/// The files the app keeps on the phone, by their path in the documents bucket. The phone
/// may take back the space when it runs out of it: they are copies.
abstract interface class KeptFiles {
  factory KeptFiles.ofThisPhone() = platform.PhoneFiles;

  /// Null when it isn't there.
  Future<Uint8List?> read(String path);

  Future<void> write(String path, Uint8List bytes);

  Future<void> remove(Iterable<String> paths);

  Future<Set<String>> list();

  /// Where another app can read it. Null when it isn't there, and always in a browser.
  Future<String?> locate(String path);

  Future<void> clear();
}
