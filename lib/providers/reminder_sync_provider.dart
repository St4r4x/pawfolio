import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../browser.dart';
import '../notifications/reminder_scheduler.dart';
import '../reminders.dart';
import 'current_user_id_provider.dart';
import 'notices_provider.dart';
import 'reminders_provider.dart';
import 'reminders_widget_provider.dart';

/// Keeps the device's scheduled notifications, and the widget on its home
/// screen, in step with the signed-in user's reminders, and clears them on
/// sign-out. Watched by the app's root widget: a screen's own listeners pause
/// while another page covers it.
final reminderSyncProvider = Provider<void>((ref) {
  // It has neither: see calendar_feed_provider.dart.
  if (ref.watch(browserProvider) != null) return;
  final scheduler = ref.watch(reminderSchedulerProvider);
  final widget = ref.watch(remindersWidgetProvider);
  final notices = ref.watch(noticesProvider).value;

  /// Null once signed out.
  Future<void> publish(List<DueItem>? items) async {
    try {
      await widget.show(items);
    } on MissingPluginException {
      // Not on Android.
    } on PlatformException catch (error) {
      debugPrint('Could not update the widget: $error');
    }
    try {
      final announced = await scheduler.scheduleAll(items ?? const [], notices!);
      if (announced && ref.mounted) await ref.read(noticesQuestionProvider.notifier).raise();
    } catch (error) {
      debugPrint('Could not schedule reminder notifications: $error');
    }
  }

  final user = ref.watch(currentUserIdProvider);
  if (!user.hasValue || notices == null) return;
  if (user.value == null) {
    publish(null);
    return;
  }
  ref.listen(
    upcomingRemindersProvider,
    (previous, next) {
      // While reloading, the value is still the previous one — possibly the
      // previous account's.
      if (!next.isLoading) next.whenData(publish);
    },
    fireImmediately: true,
  );
});
