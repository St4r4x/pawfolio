import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../browser.dart';
import '../notices.dart';
import '../notifications/reminder_scheduler.dart';
import '../reminders.dart';
import '../reminders_widget.dart';
import 'current_user_id_provider.dart';
import 'notices_provider.dart';
import 'reminders_provider.dart';
import 'reminders_widget_provider.dart';

/// Hands [items] over to the phone: to [widget], and to [scheduler] for the notifications.
/// Null once signed out. Returns whether there is anything to announce.
Future<bool> publishReminders(
  RemindersWidget widget,
  ReminderScheduler scheduler,
  List<DueItem>? items,
  Map<NoticeKind, NoticeTimes> notices,
) async {
  try {
    await widget.show(items);
    await planNextCheck(widget, items, notices);
  } on MissingPluginException {
    // Not on Android.
  } on PlatformException catch (error) {
    debugPrint('Could not update the widget: $error');
  }
  try {
    return await scheduler.scheduleAll(
      items ?? const [],
      notices,
      // The phone also runs the app without showing it, see closed_app_provider.dart.
      seen: items == null || WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
    );
  } catch (error) {
    debugPrint('Could not schedule reminder notifications: $error');
    return false;
  }
}

/// Has the phone look again at what the household did shortly before it announces something.
Future<void> planNextCheck(
  RemindersWidget widget,
  List<DueItem>? items,
  Map<NoticeKind, NoticeTimes> notices,
) {
  final now = DateTime.now();
  return widget.checkAt(
    items == null ? null : nextCheck(noticesOf(items, notices, now: now), now: now),
  );
}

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

  Future<void> publish(List<DueItem>? items) async {
    final announced = await publishReminders(widget, scheduler, items, notices!);
    if (announced && ref.mounted) await ref.read(noticesQuestionProvider.notifier).raise();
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
