import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../whats_new.dart';
import 'app_version_provider.dart';
import 'clock_provider.dart';
import 'current_user_id_provider.dart';

/// What each version brought, up to this one: the file may already tell about the next.
final whatsNewProvider = FutureProvider<List<VersionNews>>((ref) async {
  final current = await ref.watch(appVersionProvider.future);
  // Kept by this provider already.
  final source = await rootBundle.loadString('assets/nouveautes.md', cache: false);
  return [
    for (final version in parseVersions(source))
      if (compareVersions(version.version, current) <= 0) version,
  ];
});

/// When the account was created, or null when signed out.
final accountCreatedAtProvider = StreamProvider<DateTime?>(
  (ref) => authChanges().map((event) => DateTime.tryParse(event.session?.user.createdAt ?? '')),
);

const _prefsKey = 'last_version_read';

/// What the versions installed since the last time brought. Empty once it was read.
class UnreadNewsNotifier extends AsyncNotifier<List<VersionNews>> {
  @override
  Future<List<VersionNews>> build() async {
    final current = await ref.watch(appVersionProvider.future);
    final read = (await SharedPreferences.getInstance()).getString(_prefsKey);
    if (read == current) return const [];
    final versions = await ref.watch(whatsNewProvider.future);
    if (read != null) {
      return [
        for (final version in versions)
          if (compareVersions(version.version, read) > 0) version,
      ];
    }
    // Either the app was just installed, or it was before it kept track of this.
    final createdAt = await ref.watch(accountCreatedAtProvider.future);
    if (createdAt == null) return const [];
    if (ref.read(clockProvider)().difference(createdAt) < const Duration(days: 7)) {
      // Everything is new to them.
      await _keep(current);
      return const [];
    }
    return versions.take(1).toList();
  }

  Future<void> markAsRead() async {
    state = const AsyncData([]);
    await _keep(await ref.read(appVersionProvider.future));
  }

  static Future<void> _keep(String version) async =>
      (await SharedPreferences.getInstance()).setString(_prefsKey, version);
}

final unreadNewsProvider = AsyncNotifierProvider<UnreadNewsNotifier, List<VersionNews>>(
  UnreadNewsNotifier.new,
);
