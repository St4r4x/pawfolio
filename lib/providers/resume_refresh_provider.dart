import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'clock_provider.dart';
import 'offline_provider.dart';

/// Shorter absences, such as taking a photo, are not worth asking the server.
const _longEnough = Duration(minutes: 1);

/// Loads everything again when the user comes back to the app: someone in the
/// household may have changed it, and yesterday's "demain" is today. Watched by
/// the app's root widget.
final resumeRefreshProvider = Provider<void>((ref) {
  DateTime now() => ref.read(clockProvider)();
  DateTime? leftAt;
  final listener = AppLifecycleListener(
    onHide: () => leftAt = now(),
    onShow: () {
      final since = leftAt;
      if (since == null || now().difference(since) < _longEnough) return;
      // The day shown on the home screen, and the ages.
      ref.invalidate(clockProvider);
      refreshEverything(ref.invalidate);
    },
  );
  ref.onDispose(listener.dispose);
});
