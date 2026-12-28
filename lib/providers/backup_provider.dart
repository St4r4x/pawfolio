import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../backup/backup.dart';
import '../backup/backup_archive.dart';
import '../backup/backup_place.dart';
import '../repositories/backup_repository.dart';
import 'clock_provider.dart';
import 'current_user_id_provider.dart';
import 'documents_provider.dart';
import 'offline_provider.dart';
import 'outbox_provider.dart';
import 'videos_provider.dart';

final backupRepositoryProvider = Provider(
  (ref) => BackupRepository(
    Supabase.instance.client,
    ref.watch(documentsRepositoryProvider),
    ref.watch(videoToolsProvider),
  ),
);

final backupPlaceProvider = Provider((ref) => BackupPlace.ofThisPhone());

/// When the user last made a backup on this phone, or null.
class LastBackupNotifier extends AsyncNotifier<DateTime?> {
  String? _key;

  @override
  Future<DateTime?> build() async {
    _key = 'last_backup/${await ref.watch(currentUserIdProvider.future)}';
    final prefs = await SharedPreferences.getInstance();
    return DateTime.tryParse(prefs.getString(_key!) ?? '');
  }

  Future<void> report(DateTime madeOn) async {
    await future;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key!, madeOn.toIso8601String());
    state = AsyncData(madeOn);
  }
}

final lastBackupProvider = AsyncNotifierProvider<LastBackupNotifier, DateTime?>(
  LastBackupNotifier.new,
);

/// Writes everything into a file, and lets the user say where it goes. Returns how many
/// photos and documents couldn't be found, or null when the user changed their mind.
Future<int?> makeBackup(ProviderContainer container, {required OnProgress onProgress}) async {
  final place = container.read(backupPlaceProvider);
  final now = container.read(clockProvider)();
  try {
    // What was noted without a connection belongs in it.
    await container.read(outboxProvider).sendAll();
    final writer = BackupWriter(await place.create(), madeOn: now);
    final int lost;
    try {
      lost = await container
          .read(backupRepositoryProvider)
          .save(writer, now: now, onProgress: onProgress);
    } catch (_) {
      await writer.cancel();
      rethrow;
    }
    if (!await place.handOver(Backup.nameFor(now))) return null;
    await container.read(lastBackupProvider.notifier).report(now);
    return lost;
  } finally {
    await _clear(place);
  }
}

/// A backup the user chose, and what of it isn't in their account.
class OpenedBackup {
  const OpenedBackup(this._reader, this._place, this.restoration);

  final BackupReader _reader;
  final BackupPlace _place;
  final Restoration restoration;

  DateTime get madeOn => _reader.backup.madeOn;

  /// Adds [pets] to the account, with everything they are missing.
  Future<void> restore(
    ProviderContainer container,
    Iterable<PetToRestore> pets, {
    required OnProgress onProgress,
  }) async {
    try {
      await container
          .read(backupRepositoryProvider)
          .restore(restoration, pets, _reader, onProgress: onProgress);
    } finally {
      // Even halfway: some of it is there.
      refreshEverything(container.invalidate);
    }
  }

  Future<void> close() async {
    _reader.close();
    await _clear(_place);
  }
}

/// Lets the user choose a backup. Null when they don't. [onChosen] is called as soon as they
/// have: there is some waiting after that.
Future<OpenedBackup?> openBackup(
  ProviderContainer container, {
  required VoidCallback onChosen,
}) async {
  final place = container.read(backupPlaceProvider);
  // Before anything else: a browser only opens its chooser right after a tap.
  final input = await place.pick();
  if (input == null) return null;
  onChosen();
  BackupReader? reader;
  try {
    reader = BackupReader(input);
    // Or what was only just noted would seem to be missing.
    await container.read(outboxProvider).sendAll();
    final restoration = await container.read(backupRepositoryProvider).compare(reader.backup);
    return OpenedBackup(reader, place, restoration);
  } catch (_) {
    reader?.close();
    await _clear(place);
    rethrow;
  }
}

/// The phone gets rid of it by itself in the end.
Future<void> _clear(BackupPlace place) async {
  try {
    await place.clear();
  } catch (error) {
    debugPrint('Could not delete a backup: $error');
  }
}
