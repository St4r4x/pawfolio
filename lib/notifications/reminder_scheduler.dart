import 'dart:async';
import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../date_only.dart';
import '../doses.dart';
import '../notices.dart';
import '../reminders.dart';
import 'notice_tap.dart';

final reminderSchedulerProvider =
    Provider((ref) => ReminderScheduler(FlutterLocalNotificationsPlugin()));

class ReminderScheduler {
  ReminderScheduler(this._plugin, {this.now = DateTime.now});

  final FlutterLocalNotificationsPlugin _plugin;
  final DateTime Function() now;

  /// The latest [scheduleAll] call, so the next one waits for it.
  Future<void> _lastRun = Future.value();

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

  /// Has Android ask the user. Returns whether notifications are allowed from now on:
  /// refused twice, Android no longer asks, without a word.
  Future<bool> askForPermission() async =>
      await _android?.requestNotificationsPermission() ?? true;

  /// Replaces every scheduled notification with those of [items], as chosen in [notices].
  /// Returns whether there is any.
  ///
  /// Those that already show go away as well when the user has [seen] the reminders in the
  /// app. Otherwise only those about something done since: nobody has read the others. Android
  /// may then stop the app at any time, so what doesn't change is left alone, and nothing is
  /// cancelled before the rest is planned.
  ///
  /// Calls run one after the other: two overlapping runs would mix their
  /// cancellations and schedules.
  Future<bool> scheduleAll(
    List<DueItem> items,
    NoticeChoices notices, {
    bool seen = true,
  }) {
    final run = _lastRun.then((_) => _replaceAll(items, notices, seen: seen));
    _lastRun = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  Future<bool> _replaceAll(
    List<DueItem> items,
    NoticeChoices notices, {
    required bool seen,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final subjects = <String, Object?>{};
    final planned = <int, PendingNotificationRequest>{};
    final now = this.now();
    if (seen) {
      await _plugin.cancelAll();
    } else {
      for (final request in await _plugin.pendingNotificationRequests()) {
        planned[request.id] = request;
      }
      subjects.addAll(
        await _clearSettled(
          items,
          jsonDecode(prefs.getString(_subjectsKey) ?? '{}') as Map,
          aboutToShow: [
            for (final id in planned.keys)
              if (_hasCome(id, now)) id,
          ],
        ),
      );
      planned.removeWhere((id, _) => _hasCome(id, now));
    }
    final canBeExact = await _android?.canScheduleExactNotifications() ?? false;
    final sameTime = <DateTime, int>{};
    final wanted = {
      for (final notice in noticesOf(items, notices, now: now))
        _idAt(notice.at, sameTime.update(notice.at, (count) => count + 1, ifAbsent: () => 0)):
            notice,
    };
    for (final MapEntry(key: id, value: notice) in wanted.entries) {
      subjects['$id'] = [
        for (final (:item, :dose) in notice.announced) _subjectOf(item, dose),
      ];
    }
    await prefs.setString(_subjectsKey, jsonEncode(subjects));

    /// Whether [id] says it already. No longer in [planned] from then on.
    bool isPlanned(int id, String title, List<String> lines, String? payload) =>
        switch (planned.remove(id)) {
          final request? =>
            request.title == title &&
                request.body == _onOneLine(lines) &&
                (request.payload ?? '') == (payload ?? ''),
          null => false,
        };

    for (final MapEntry(key: id, value: notice) in wanted.entries) {
      final payload = NoticeTap.payloadOf(notice.announced);
      if (isPlanned(id, notice.petName, notice.lines, payload)) continue;
      // Its time may come while the others are being scheduled, after its first version was
      // cancelled. The plugin refuses it then, and the next ones would be lost with it.
      final soonest = this.now().add(const Duration(seconds: 2));
      final at = notice.at.isAfter(soonest) ? notice.at : soonest;
      await _schedule(
        id,
        at,
        title: notice.petName,
        lines: notice.lines,
        shownFor: notice.until?.difference(notice.at),
        payload: payload,
        buttons: switch (notice.announced) {
          [(item: _, dose: _?)] => const {NoticeAction.done: 'Donné'},
          [(item: _, dose: _?), ...] => const {NoticeAction.done: 'Tout est donné'},
          // Nothing is left to do about an appointment.
          [(:final item, dose: _)] when !item.isAppointment => {
            NoticeAction.done: doneLabel(item),
            if (item.canBePostponed) NoticeAction.postpone: 'Reporter',
          },
          // Each has a form of its own: the reminders page is the place to start.
          _ => const {},
        },
        // Fine for a vaccine, an hour's delay is not for a tablet to give at eight.
        exact: canBeExact && notice.until != null,
      );
    }
    // Better than falling silent on a treatment for life.
    if (dosesToAnnounce(items, now: now).next case final next?) {
      final id = _idAt(next.at, 999);
      if (!isPlanned(id, pausedTitle, const [pausedText], null)) {
        await _schedule(id, next.at, title: pausedTitle, lines: const [pausedText]);
      }
    }
    for (final id in planned.keys) {
      await _plugin.cancel(id: id);
    }
    return wanted.isNotEmpty;
  }

  /// What each notification is about, by its id: Android doesn't tell.
  static const _subjectsKey = 'notice_subjects';

  /// Not the same any more once [item] is put off, or done and due again.
  static String _subjectOf(DueItem item, Dose? dose) => [
    item.source.json,
    item.recordId,
    dateOnly(dose?.day ?? item.dueDate),
    ?dose?.number,
  ].join(' ');

  static String _onOneLine(List<String> lines) => lines.join(' · ');

  /// The same number each time for the same moment, and another one than any notification that
  /// already shows, which it would replace: those are from earlier. Less than a thousand come
  /// at once, and Android wants a number that fits in 31 bits.
  static int _idAt(DateTime at, int index) =>
      (at.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute) % (1 << 21) * 1000 + index;

  /// Whether the time of the planned notification [id] has come. Android may keep it for up to
  /// an hour more, and a phone that was off for longer: past a day, it won't come.
  static bool _hasCome(int id, DateTime now) =>
      (now.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute - id ~/ 1000) % (1 << 21) <
      Duration.minutesPerDay;

  /// Takes away the notifications that show, or are [aboutToShow], and are about something done
  /// since. Returns what the others are about, out of [subjects].
  Future<Map<String, Object?>> _clearSettled(
    List<DueItem> items,
    Map<dynamic, dynamic> subjects, {
    required List<int> aboutToShow,
  }) async {
    final due = {for (final item in items) _subjectOf(item, item.dose)};
    final left = <String, Object?>{};
    final shown = [for (final shown in await _plugin.getActiveNotifications()) ?shown.id];
    for (final id in {...shown, ...aboutToShow}) {
      final about = subjects['$id'] as List?;
      if (about != null && about.any(due.contains)) {
        left['$id'] = about;
      } else if (about != null || !shown.contains(id)) {
        await _plugin.cancel(id: id);
      }
    }
    return left;
  }

  /// Unless it is [exact], Android picks its moment to spare the battery, up to an hour
  /// later.
  Future<void> _schedule(
    int id,
    DateTime at, {
    required String title,
    required List<String> lines,
    Map<NoticeAction, String> buttons = const {},
    Duration? shownFor,
    String? payload,
    bool exact = false,
  }) => _plugin.zonedSchedule(
    id: id,
    title: title,
    // On a single line, until it is unfolded.
    body: _onOneLine(lines),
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
        styleInformation: BigTextStyleInformation(lines.join('\n')),
        actions: [
          for (final MapEntry(key: action, value: label) in buttons.entries)
            // They open the app, rather than act behind its back: only there can it say
            // that there is no connection, or that someone else was faster.
            AndroidNotificationAction(action.name, label, showsUserInterface: true),
        ],
      ),
    ),
    androidScheduleMode: exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle,
  );
}
