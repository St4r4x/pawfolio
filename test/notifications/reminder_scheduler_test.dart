import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/notifications/reminder_scheduler.dart';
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
    ]);

    final schedules = calls.where((call) => call.method == 'zonedSchedule');
    expect(calls.first.method, 'cancelAll');
    final scheduled = [
      for (final call in schedules)
        DateTime.parse('${(call.arguments as Map)['scheduledDateTime']}Z').toLocal(),
    ];
    expect((schedules.last.arguments as Map)['timeZoneName'], 'Etc/UTC');
    expect(scheduled, [DateTime(year, 1, 15, 9), DateTime(year, 7, 15, 9)]);
  });

  test('overlapping calls run one after the other, so the last one wins', () async {
    final scheduler = ReminderScheduler(FlutterLocalNotificationsPlugin());
    final due = DateTime(DateTime.now().year + 1, 1, 15);

    await Future.wait([
      scheduler.scheduleAll([dueItem('A', due), dueItem('B', due)]),
      scheduler.scheduleAll([dueItem('C', due)]),
    ]);

    expect(
      [
        for (final call in calls)
          if (call.method == 'cancelAll')
            'cancelAll'
          else if (call.method == 'zonedSchedule')
            (call.arguments as Map)['body'],
      ],
      ['cancelAll', 'A', 'B', 'cancelAll', 'C'],
    );
  });

  test('asks to send notifications once, when there is one to send', () async {
    const question = 'requestNotificationsPermission';
    int questions() => calls.where((call) => call.method == question).length;
    final scheduler = ReminderScheduler(FlutterLocalNotificationsPlugin());
    final due = DateTime(DateTime.now().year + 1, 1, 15);

    await scheduler.init();
    await scheduler.scheduleAll([]);
    await scheduler.scheduleAll([dueItem('En retard', DateTime(2020))]);
    expect(questions(), 0);

    await scheduler.scheduleAll([dueItem('A', due)]);
    await scheduler.scheduleAll([dueItem('A', due), dueItem('B', due)]);
    expect(questions(), 1);
  });
}
