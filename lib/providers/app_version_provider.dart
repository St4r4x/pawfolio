import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../app_config.dart';
import '../app_installer.dart';
import '../app_updates.dart';
import '../browser.dart';

/// The version of the app, as shown in the store.
final appVersionProvider = FutureProvider<String>(
  (ref) async => (await PackageInfo.fromPlatform()).version,
);

/// Where to download a newer version of the app, when there is one.
final appUpdateProvider = FutureProvider<Uri?>((ref) async {
  // A page is always the latest version.
  if (AppConfig.updatesRepo.isEmpty || ref.watch(browserProvider) != null) return null;
  final build = int.tryParse((await PackageInfo.fromPlatform()).buildNumber);
  if (build == null) return null;
  final update = await AppUpdates(repo: AppConfig.updatesRepo).newerThan(build);
  if (update == null && ref.read(updateDownloadProvider).percent == null) {
    await ref.read(appInstallerProvider).clear();
  }
  return update;
});

final appInstallerProvider = Provider((ref) => AppInstaller());

/// How the download of a newer version is going. [percent] is null when none is.
typedef UpdateDownload = ({int? percent, bool failed});

/// Kept out of the home screen, which can be left in the meantime.
class UpdateDownloadNotifier extends Notifier<UpdateDownload> {
  @override
  UpdateDownload build() => (percent: null, failed: false);

  Future<void> start(Uri download) async {
    if (state.percent != null) return;
    state = (percent: 0, failed: false);
    try {
      await ref
          .read(appInstallerProvider)
          .install(
            download,
            onProgress: (part) => state = (percent: (part * 100).floor(), failed: false),
          );
      state = (percent: null, failed: false);
    } catch (error) {
      debugPrint('Could not install the new version: $error');
      state = (percent: null, failed: true);
    }
  }
}

final updateDownloadProvider = NotifierProvider<UpdateDownloadNotifier, UpdateDownload>(
  UpdateDownloadNotifier.new,
);
