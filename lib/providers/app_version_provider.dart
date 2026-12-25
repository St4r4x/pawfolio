import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../app_config.dart';
import '../app_updates.dart';

/// The version of the app, as shown in the store.
final appVersionProvider = FutureProvider<String>(
  (ref) async => (await PackageInfo.fromPlatform()).version,
);

/// Where to download a newer version of the app, when there is one.
final appUpdateProvider = FutureProvider<Uri?>((ref) async {
  if (AppConfig.updatesRepo.isEmpty) return null;
  final build = int.tryParse((await PackageInfo.fromPlatform()).buildNumber);
  return build == null ? null : AppUpdates(repo: AppConfig.updatesRepo).newerThan(build);
});
