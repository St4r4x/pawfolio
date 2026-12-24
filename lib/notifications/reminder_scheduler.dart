import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../reminders.dart';

final reminderSchedulerProvider =
    Provider((ref) => ReminderScheduler(FlutterLocalNotificationsPlugin()));

class ReminderScheduler {
  ReminderScheduler(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;

  /// The latest [scheduleAll] call, so the next one waits for it.
  Future<void> _lastRun = Future.value();
  bool _askedForPermission = false;

  Future<void> init() async {
    tzdata.initializeTimeZones();
    const androidInit = AndroidInitializationSettings('ic_notification');
    await _plugin.initialize(settings: const InitializationSettings(android: androidInit));
  }

  /// Asks to send notifications, once there is one to send: before that, there
  /// is no telling what the question is about.
  Future<void> _askForPermission() async {
    if (_askedForPermission) return;
    _askedForPermission = true;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (error) {
      debugPrint('Could not ask to send notifications: $error');
    }
  }

  /// Replaces every scheduled notification with one per item in [items], at
  /// 9:00 device time on its due date.
  ///
  /// Calls run one after the other: two overlapping runs would mix their
  /// cancellations and schedules.
  Future<void> scheduleAll(List<DueItem> items) {
    final run = _lastRun.then((_) => _replaceAll(items));
    _lastRun = run.catchError((_) {});
    return run;
  }

  // Uses inexact scheduling (not "exact alarm") so no separate
  // SCHEDULE_EXACT_ALARM permission dance is needed — a health reminder a
  // few minutes/within a maintenance window off is fine; only
  // POST_NOTIFICATIONS (Android 13+) is actually required.
  Future<void> _replaceAll(List<DueItem> items) async {
    await _plugin.cancelAll();
    final now = DateTime.now();
    var scheduled = false;
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final due = item.dueDate;
      // DateTime resolves 9:00 in the device's own timezone, clock changes
      // included. It is then handed over in UTC, which names the same instant
      // without needing the device timezone's name.
      final localTime = DateTime(due.year, due.month, due.day, 9);
      if (localTime.isBefore(now)) continue;
      await _plugin.zonedSchedule(
        id: i,
        title: item.petName,
        body: item.label,
        scheduledDate: tz.TZDateTime.from(localTime, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('reminders', 'Rappels'),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
      scheduled = true;
    }
    // Not waited for: the next run must not hang on the user's answer.
    if (scheduled) unawaited(_askForPermission());
  }
}
