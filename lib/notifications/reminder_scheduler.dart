import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../doses.dart';
import '../formatting.dart';
import '../notices.dart';
import '../reminders.dart';
import 'notice_tap.dart';

final reminderSchedulerProvider =
    Provider((ref) => ReminderScheduler(FlutterLocalNotificationsPlugin()));

class ReminderScheduler {
  ReminderScheduler(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;

  /// The latest [scheduleAll] call, so the next one waits for it.
  Future<void> _lastRun = Future.value();
  bool _askedForPermission = false;

  /// Calls [onOpened] each time a notification is tapped, including the one that
  /// started the app, with the button that was if any.
  Future<void> init({required void Function(NoticeTap? tap) onOpened}) async {
    void open(NotificationResponse? response) =>
        onOpened(NoticeTap.parse(action: response?.actionId, payload: response?.payload));

    tzdata.initializeTimeZones();
    const androidInit = AndroidInitializationSettings('ic_notification');
    await _plugin.initialize(
      settings: const InitializationSettings(android: androidInit),
      onDidReceiveNotificationResponse: open,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) open(launch?.notificationResponse);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Whether the phone lets the app send notifications.
  Future<bool> get allowed async => await _android?.areNotificationsEnabled() ?? true;

  /// Where they are allowed again: once refused, the app can't ask any more.
  Future<void> openPhoneSettings() async => _android?.openAppNotificationSettings();

  /// Asks to send notifications, once there is one to send: before that, there
  /// is no telling what the question is about.
  Future<void> _askForPermission() async {
    if (_askedForPermission) return;
    _askedForPermission = true;
    try {
      await _android?.requestNotificationsPermission();
    } catch (error) {
      debugPrint('Could not ask to send notifications: $error');
    }
  }

  /// Replaces every scheduled notification with those of [items], at the times
  /// chosen in [notices].
  ///
  /// Calls run one after the other: two overlapping runs would mix their
  /// cancellations and schedules.
  Future<void> scheduleAll(List<DueItem> items, Map<NoticeKind, NoticeTimes> notices) {
    final run = _lastRun.then((_) => _replaceAll(items, notices));
    _lastRun = run.catchError((_) {});
    return run;
  }

  Future<void> _replaceAll(List<DueItem> items, Map<NoticeKind, NoticeTimes> notices) async {
    await _plugin.cancelAll();
    final now = DateTime.now();
    var scheduled = 0;
    Future<void> announce(
      DateTime at, {
      required String title,
      required String body,
      DateTime? until,
      String? payload,
      Map<NoticeAction, String> buttons = const {},
    }) async {
      if (at.isBefore(now)) return;
      await _schedule(
        scheduled++,
        at,
        title: title,
        body: body,
        shownFor: until?.difference(at),
        payload: payload,
        buttons: buttons,
      );
    }

    for (final item in items.where((item) => item.dose == null)) {
      final kind = item.isAppointment ? NoticeKind.appointment : NoticeKind.care;
      final times = notices[kind] ?? kind.usual;
      for (final at in [
        ...times.on(item.dueDate, time: item.time),
        // An appointment is over by then.
        if (!item.isAppointment) ?times.againAfter(item.dueDate),
      ]) {
        await announce(
          at,
          title: item.petName,
          // An appointment is only useful with its day and time. The rest is to be
          // done today, unless it says otherwise.
          body: item.isAppointment || daysUntil(item.dueDate, now: at) != 0
              ? '${dueLabel(item, now: at)} : ${item.title}'
              : item.title,
          payload: NoticeTap.payloadOf(item),
          // Nothing is left to do about an appointment.
          buttons: item.isAppointment
              ? const {}
              : {
                  NoticeAction.done: item.source == ReminderSource.weighing ? 'Peser' : 'Fait',
                  NoticeAction.postpone: 'Reporter',
                },
        );
      }
    }
    final doses = dosesToAnnounce(items, now: now);
    for (final (item, dose) in doses.announced) {
      await announce(
        dose.at,
        title: item.petName,
        body: 'À donner à ${timeLabel(dose.time)} : ${item.title}',
        // Next to the evening's, this morning's would ask for a second tablet.
        until: item.course!.endOf(dose),
        payload: NoticeTap.payloadOf(item, dose: dose),
        buttons: const {NoticeAction.done: 'Donné'},
      );
    }
    // Better than falling silent on a treatment for life.
    if (doses.next case final next?) {
      await announce(
        next.at,
        title: 'Un traitement est en cours',
        body: 'Ouvre Pawfolio pour continuer à recevoir ses rappels.',
      );
    }
    // Not waited for: the next run must not hang on the user's answer.
    if (scheduled > 0) unawaited(_askForPermission());
  }

  // Uses inexact scheduling (not "exact alarm") so no separate
  // SCHEDULE_EXACT_ALARM permission dance is needed — a health reminder a
  // few minutes/within a maintenance window off is fine; only
  // POST_NOTIFICATIONS (Android 13+) is actually required.
  Future<void> _schedule(
    int id,
    DateTime at, {
    required String title,
    required String body,
    required Map<NoticeAction, String> buttons,
    Duration? shownFor,
    String? payload,
  }) => _plugin.zonedSchedule(
    id: id,
    title: title,
    body: body,
    payload: payload,
    // DateTime resolved it in the device's own timezone, clock changes
    // included. It is then handed over in UTC, which names the same instant
    // without needing the device timezone's name.
    scheduledDate: tz.TZDateTime.from(at, tz.UTC),
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        'reminders',
        'Rappels',
        timeoutAfter: shownFor?.inMilliseconds,
        actions: [
          for (final MapEntry(key: action, value: label) in buttons.entries)
            // They open the app, rather than act behind its back: only there can it say
            // that there is no connection, or that someone else was faster.
            AndroidNotificationAction(action.name, label, showsUserInterface: true),
        ],
      ),
    ),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
  );
}
