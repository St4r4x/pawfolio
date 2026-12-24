import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifications/reminder_scheduler.dart';
import '../reminders.dart';
import 'current_user_id_provider.dart';
import 'reminders_provider.dart';

/// Keeps the device's scheduled notifications in step with the signed-in
/// user's reminders, and clears them on sign-out. Watched by the app's root
/// widget: a screen's own listeners pause while another page covers it.
final reminderSyncProvider = Provider<void>((ref) {
  final scheduler = ref.watch(reminderSchedulerProvider);

  Future<void> schedule(List<DueItem> items) async {
    try {
      await scheduler.scheduleAll(items);
    } catch (error) {
      debugPrint('Could not schedule reminder notifications: $error');
    }
  }

  final user = ref.watch(currentUserIdProvider);
  if (!user.hasValue) return;
  if (user.value == null) {
    schedule(const []);
    return;
  }
  ref.listen(
    upcomingRemindersProvider,
    (previous, next) {
      // While reloading, the value is still the previous one — possibly the
      // previous account's.
      if (!next.isLoading) next.whenData(schedule);
    },
    fireImmediately: true,
  );
});
