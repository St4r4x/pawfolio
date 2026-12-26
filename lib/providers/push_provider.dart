import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../browser.dart';
import '../push_device.dart';
import '../push_notices.dart';
import '../reminders.dart';
import '../repositories/push_repository.dart';
import 'clock_provider.dart';
import 'current_user_id_provider.dart';
import 'notices_provider.dart';
import 'reminders_provider.dart';

final pushRepositoryProvider = Provider<PushRepository>(
  (ref) => SupabasePushRepository(Supabase.instance.client),
);

/// Whether this browser receives notifications.
enum PushState {
  /// In the Android app, which plans its own, and in browsers that can't.
  unavailable,
  off,

  /// The user refused: only the phone's settings can change that.
  blocked,
  on,
}

class PushNotifier extends AsyncNotifier<PushState> {
  PushDevice get _device => ref.read(pushDeviceProvider);

  @override
  Future<PushState> build() async {
    if (ref.watch(browserProvider) == null || !ref.watch(pushDeviceProvider).isSupported) {
      return PushState.unavailable;
    }
    // It is changed in the phone's settings, outside the app.
    final listener = AppLifecycleListener(
      onResume: () {
        if ((state.value == PushState.blocked) != (_device.permission == PushPermission.denied)) {
          ref.invalidateSelf();
        }
      },
    );
    ref.onDispose(listener.dispose);
    final isSignedOut = await ref.watch(currentUserIdProvider.future) == null;
    switch (_device.permission) {
      case PushPermission.denied:
        return PushState.blocked;
      case PushPermission.notAsked:
        return PushState.off;
      case PushPermission.granted:
        try {
          if (await _device.address() == null) return PushState.off;
          if (!isSignedOut) return PushState.on;
          // From another device, or the session is over. Whoever comes next has nothing to do
          // with these reminders.
          await _device.unsubscribe();
          return PushState.off;
        } catch (error) {
          // A private tab, for one, can't be reached once closed.
          debugPrint('No notifications here: $error');
          return PushState.unavailable;
        }
    }
  }

  /// To call right after a tap: Safari asks the user at no other time. Returns what came of it.
  Future<PushState> start() async {
    final permission = await _device.askForPermission();
    if (permission != PushPermission.granted) {
      final refused = permission == PushPermission.denied ? PushState.blocked : PushState.off;
      state = AsyncData(refused);
      return refused;
    }
    final address = await _device.subscribe(await ref.read(pushRepositoryProvider).publicKey());
    try {
      await _plan(address, await ref.read(upcomingRemindersProvider.future));
    } catch (_) {
      // It would say that it is on, and nothing would come.
      await _device.unsubscribe();
      rethrow;
    }
    state = const AsyncData(PushState.on);
    return PushState.on;
  }

  Future<void> stop() async {
    if (state.value != PushState.on) return;
    final address = await _device.address();
    // First: from then on, nothing shows on this phone, even without a connection.
    await _device.unsubscribe();
    state = const AsyncData(PushState.off);
    if (address == null) return;
    try {
      await ref.read(pushRepositoryProvider).forget(address);
    } catch (error) {
      // It finds out by itself, the next time it sends something.
      debugPrint('Could not tell the server to stop: $error');
    }
  }

  Future<void> _plan(PushAddress address, List<DueItem> items) async =>
      ref.read(pushRepositoryProvider).plan(
        address,
        pushNotices(
          items,
          await ref.read(noticesProvider.future),
          now: ref.read(clockProvider)(),
        ),
      );

  /// The latest [publish] call, so that the next one waits for it: the older of two could
  /// otherwise arrive last.
  Future<void> _lastRun = Future.value();

  Future<void> publish(List<DueItem> items) => _lastRun = _lastRun.then((_) async {
    try {
      final address = await _device.address();
      // The browser has forgotten it, or it was stopped in the meantime.
      if (address == null || !ref.mounted) return;
      await _plan(address, items);
    } catch (error) {
      // The next change, or the next time the app is opened, will do.
      debugPrint('Could not plan the notifications: $error');
    }
  });
}

final pushProvider = AsyncNotifierProvider<PushNotifier, PushState>(PushNotifier.new);

/// Keeps what the server has to announce in step with the reminders, as reminderSyncProvider
/// does on Android. Watched by the app's root widget.
final pushSyncProvider = Provider<void>((ref) {
  final push = ref.watch(pushProvider);
  if (push.isLoading || push.value != PushState.on) return;
  if (!ref.watch(noticesProvider).hasValue) return;
  ref.listen(
    upcomingRemindersProvider,
    (_, next) {
      if (!next.isLoading) next.whenData(ref.read(pushProvider.notifier).publish);
    },
    fireImmediately: true,
  );
});
