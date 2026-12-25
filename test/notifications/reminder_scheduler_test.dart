import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/notices.dart';
import 'package:pawfolio/notifications/reminder_scheduler.dart';
import 'package:pawfolio/reminders.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import '../due_item.dart';

void main() {
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final calls = <MethodCall>[];

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    tzdata.initializeTimeZones();
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return call.method == 'initialize' ? true : null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('schedules at 9:00 device time and skips dates already past', () async {
    final year = DateTime.now().year + 1;
    await ReminderScheduler(FlutterLocalNotificationsPlugin()).scheduleAll([
      dueItem('En retard', DateTime(2020)),
      dueItem('Hiver', DateTime(year, 1, 15)),
      dueItem('Été', DateTime(year, 7, 15)),
    ], const {});

    final schedules = calls.where((call) => call.method == 'zonedSchedule');
    expect(calls.first.method, 'cancelAll');
    final scheduled = [
      for (final call in schedules)
        DateTime.parse('${(call.arguments as Map)['scheduledDateTime']}Z').toLocal(),
    ];
    expect((schedules.last.arguments as Map)['timeZoneName'], 'Etc/UTC');
    expect(scheduled, [
      DateTime(year, 1, 15, 9),
      // Once more, in case it is still to do.
      DateTime(year, 1, 18, 9),
      DateTime(year, 7, 15, 9),
      DateTime(year, 7, 18, 9),
    ]);
  });

  test('announces an appointment the evening before, with its time', () async {
    final year = DateTime.now().year + 1;
    DueItem visit(String label, int day, TimeOfDay? time) =>
        dueItem(label, DateTime(year, 1, day), source: ReminderSource.vetVisit, time: time);
    await ReminderScheduler(FlutterLocalNotificationsPlugin()).scheduleAll([
      visit('Contrôle', 15, const TimeOfDay(hour: 8, minute: 30)),
      visit('Détartrage', 20, const TimeOfDay(hour: 14, minute: 0)),
      visit('Bilan', 25, null),
    ], const {});

    final scheduled = [
      for (final call in calls)
        if (call.method == 'zonedSchedule') call.arguments as Map,
    ];
    expect(
      [
        for (final call in scheduled)
          (DateTime.parse('${call['scheduledDateTime']}Z').toLocal(), call['body']),
      ],
      [
        (DateTime(year, 1, 14, 18), 'Demain à 8 h 30 : Contrôle'),
        (DateTime(year, 1, 19, 18), 'Demain à 14 h : Détartrage'),
        (DateTime(year, 1, 20, 9), "Aujourd'hui à 14 h : Détartrage"),
        (DateTime(year, 1, 24, 18), 'Demain : Bilan'),
        (DateTime(year, 1, 25, 9), "Aujourd'hui : Bilan"),
      ],
    );
    // One replaces another with the same number.
    expect({for (final call in scheduled) call['id']}, hasLength(5));
  });

  test('follows the times chosen, and says what is only for the next day', () async {
    final year = DateTime.now().year + 1;
    await ReminderScheduler(FlutterLocalNotificationsPlugin()).scheduleAll(
      [
        dueItem('Milbemax', DateTime(year, 1, 15), amount: '2 comprimés'),
        dueItem('Contrôle', DateTime(year, 1, 20), source: ReminderSource.vetVisit),
      ],
      const {
        NoticeKind.care: NoticeTimes(
          dayBefore: TimeOfDay(hour: 20, minute: 30),
          sameDay: TimeOfDay(hour: 7, minute: 0),
        ),
        NoticeKind.appointment: NoticeTimes(),
      },
    );

    expect(
      [
        for (final call in calls)
          if (call.method == 'zonedSchedule')
            (
              DateTime.parse('${(call.arguments as Map)['scheduledDateTime']}Z').toLocal(),
              (call.arguments as Map)['body'],
            ),
      ],
      [
        (DateTime(year, 1, 14, 20, 30), 'Demain : Milbemax, 2 comprimés'),
        (DateTime(year, 1, 15, 7), 'Milbemax, 2 comprimés'),
        (DateTime(year, 1, 18, 7), '3 jours de retard : Milbemax, 2 comprimés'),
      ],
    );
  });

  test('overlapping calls run one after the other, so the last one wins', () async {
    final scheduler = ReminderScheduler(FlutterLocalNotificationsPlugin());
    final due = DateTime(DateTime.now().year + 1, 1, 15);

    await Future.wait([
      scheduler.scheduleAll([dueItem('A', due), dueItem('B', due)], const {}),
      scheduler.scheduleAll([dueItem('C', due)], const {}),
    ]);

    expect(
      [
        for (final call in calls)
          if (call.method == 'cancelAll')
            'cancelAll'
          else if (call.method == 'zonedSchedule')
            (call.arguments as Map)['body'],
      ],
      [
        'cancelAll',
        'A',
        '3 jours de retard : A',
        'B',
        '3 jours de retard : B',
        'cancelAll',
        'C',
        '3 jours de retard : C',
      ],
    );
  });

  group('a tapped notification', () {
    var opened = 0;

    Future<void> start({required bool byNotification}) async {
      opened = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => switch (call.method) {
          'initialize' => true,
          'getNotificationAppLaunchDetails' => {
            'notificationLaunchedApp': byNotification,
            'notificationResponse': {'notificationId': 0, 'notificationResponseType': 0},
          },
          _ => null,
        },
      );
      await ReminderScheduler(FlutterLocalNotificationsPlugin()).init(onOpened: () => opened++);
    }

    test('is reported when it started the app', () async {
      await start(byNotification: true);
      expect(opened, 1);
    });

    test('is reported when the app was already there', () async {
      await start(byNotification: false);
      expect(opened, 0);

      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(
          const MethodCall('didReceiveNotificationResponse', {
            'notificationId': 0,
            'notificationResponseType': 0,
          }),
        ),
        (_) {},
      );
      expect(opened, 1);
    });
  });

  test('asks to send notifications once, when there is one to send', () async {
    const question = 'requestNotificationsPermission';
    int questions() => calls.where((call) => call.method == question).length;
    final scheduler = ReminderScheduler(FlutterLocalNotificationsPlugin());
    final due = DateTime(DateTime.now().year + 1, 1, 15);

    await scheduler.init(onOpened: () {});
    await scheduler.scheduleAll([], const {});
    await scheduler.scheduleAll([dueItem('En retard', DateTime(2020))], const {});
    expect(questions(), 0);

    await scheduler.scheduleAll([dueItem('A', due)], const {});
    await scheduler.scheduleAll([dueItem('A', due), dueItem('B', due)], const {});
    expect(questions(), 1);
  });

  test('announces each dose at its time, then asks to open the app again', () async {
    final now = DateTime.now();
    DateTime at(int days, int hour) => DateTime(now.year, now.month, now.day + days, hour);
    final course = DueItem.nextDose(
      Treatment(
        id: 't1',
        petId: 'p1',
        type: 'other',
        name: 'Cardalis',
        amount: '½ comprimé',
        dateGiven: at(1, 0),
        doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
      ),
      petName: 'Rex',
    )!;
    // Turned off for vaccines: a dose has its own time.
    await ReminderScheduler(FlutterLocalNotificationsPlugin()).scheduleAll(
      [course],
      const {NoticeKind.care: NoticeTimes()},
    );

    final notifications = [
      for (final call in calls)
        if (call.method == 'zonedSchedule') call.arguments as Map,
    ];
    final scheduled = [
      for (final notification in notifications)
        (
          DateTime.parse('${notification['scheduledDateTime']}Z').toLocal(),
          notification['title'],
          notification['body'],
        ),
    ];
    expect(scheduled.first, (at(1, 8), 'Rex', 'À donner à 8 h : Cardalis, ½ comprimé'));
    expect(scheduled[1], (at(1, 20), 'Rex', 'À donner à 20 h : Cardalis, ½ comprimé'));
    // The morning's doesn't stay next to the evening's: that would be two to give.
    Duration shownFor(int index) => Duration(
      milliseconds: (notifications[index]['platformSpecifics'] as Map)['timeoutAfter'] as int,
    );
    expect(shownFor(0), at(1, 20).difference(at(1, 8)));
    expect(shownFor(1), at(2, 8).difference(at(1, 20)));
    expect(scheduled, hasLength(29 * 2 + 1));
    expect(scheduled.last, (
      at(30, 8),
      'Un traitement est en cours',
      'Ouvre Pawfolio pour continuer à recevoir ses rappels.',
    ));
  });
}
