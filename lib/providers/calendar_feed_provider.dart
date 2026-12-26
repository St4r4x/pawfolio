import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../browser.dart';
import '../calendar_feed.dart';
import '../reminders.dart';
import '../repositories/calendar_repository.dart';
import 'clock_provider.dart';
import 'current_user_id_provider.dart';
import 'notices_provider.dart';
import 'push_provider.dart';
import 'reminders_provider.dart';

final calendarRepositoryProvider = Provider<CalendarRepository>(
  (ref) => SupabaseCalendarRepository(Supabase.instance.client),
);

/// The calendar that stands in for notifications in a browser: where its file is, or
/// null as long as the user hasn't asked for it.
class CalendarFeedNotifier extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    if (ref.watch(browserProvider) == null) return null;
    if (await ref.watch(currentUserIdProvider.future) == null) return null;
    return ref.watch(calendarRepositoryProvider).find();
  }

  Future<String> _feed(List<DueItem> items) async => calendarFeed(
    items,
    await ref.read(noticesProvider.future),
    now: ref.read(clockProvider)(),
  );

  Future<void> start() async {
    if (await future != null) return;
    final feed = await _feed(await ref.read(upcomingRemindersProvider.future));
    state = AsyncData(await ref.read(calendarRepositoryProvider).create(feed));
  }

  Future<void> stop() async {
    final path = await future;
    if (path == null) return;
    await ref.read(calendarRepositoryProvider).delete(path);
    state = const AsyncData(null);
  }

  /// The latest [publish] call, so that the next one waits for it: the older of two
  /// could otherwise arrive last.
  Future<void> _lastRun = Future.value();

  Future<void> publish(List<DueItem> items) => _lastRun = _lastRun.then((_) async {
    final path = state.value;
    // While reloading, the value is still the previous one: maybe the previous account's.
    if (path == null || state.isLoading) return;
    try {
      await ref.read(calendarRepositoryProvider).replace(path, await _feed(items));
    } catch (error) {
      // The next change, or the next time the app is opened, will do.
      debugPrint('Could not update the calendar: $error');
    }
  });
}

final calendarFeedProvider = AsyncNotifierProvider<CalendarFeedNotifier, String?>(
  CalendarFeedNotifier.new,
);

/// Keeps the calendar in step with the reminders, as reminderSyncProvider does for
/// notifications. Watched by the app's root widget.
final calendarSyncProvider = Provider<void>((ref) {
  if (ref.watch(browserProvider) == null) return;
  if (ref.watch(calendarFeedProvider).value == null) return;
  // Its alerts follow the hours chosen in the profile.
  if (!ref.watch(noticesProvider).hasValue) return;
  ref.listen(
    upcomingRemindersProvider,
    (_, next) {
      if (!next.isLoading) next.whenData(ref.read(calendarFeedProvider.notifier).publish);
    },
    fireImmediately: true,
  );
});

/// Whether something will tell the user when the time comes: always in the Android app, and
/// in a browser once it receives notifications, or once the calendar is there.
final remindersAnnouncedProvider = Provider<bool>(
  (ref) =>
      ref.watch(browserProvider) == null ||
      ref.watch(pushProvider).value == PushState.on ||
      ref.watch(calendarFeedProvider).value != null,
);

const _prefsKey = 'calendar_offer_closed';

/// Whether the home screen still offers notifications, or the calendar where there are none.
class CalendarOfferNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final browser = ref.watch(browserProvider);
    // One thing at a time: an iPhone is first told how to get the icon.
    if (browser == null || browser.isApple && !browser.isOnHomeScreen) return false;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_prefsKey) ?? false) return false;
    if (await ref.watch(pushProvider.future) case PushState.on || PushState.blocked) return false;
    if (await ref.watch(calendarFeedProvider.future) != null) return false;
    // Before that, there is no telling what it is about.
    return (await ref.watch(upcomingRemindersProvider.future)).isNotEmpty;
  }

  Future<void> close() async {
    state = const AsyncData(false);
    await (await SharedPreferences.getInstance()).setBool(_prefsKey, true);
  }
}

final calendarOfferProvider = AsyncNotifierProvider<CalendarOfferNotifier, bool>(
  CalendarOfferNotifier.new,
);
