import 'package:archive/archive.dart';

import 'backup_place_io.dart' if (dart.library.js_interop) 'backup_place_web.dart' as platform;

/// Where backups come from and go to. The app keeps none: on the same phone, one would be
/// lost with everything else.
abstract interface class BackupPlace {
  factory BackupPlace.ofThisPhone() = platform.PhonePlace;

  /// Where to write the next one.
  Future<OutputStream> create();

  /// Lets the user say where the one that was just written goes, under [name]. False when
  /// they would rather not.
  Future<bool> handOver(String name);

  /// Lets the user choose one. Null when they don't. In a browser, right after a tap only.
  Future<InputStream?> pick();

  /// Forgets what was written or chosen last.
  Future<void> clear();
}
