import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/notifications/reminder_scheduler.dart';
import 'package:pawfolio/reminders.dart';
import 'package:timezone/data/latest.dart' as tzdata;

DueItem _item(String label, DateTime dueDate) =>
    DueItem(petId: 'p1', petName: 'Rex', label: label, dueDate: dueDate);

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
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('schedules at 9:00 device time and skips dates already past', () async {
    final year = DateTime.now().year + 1;
    await ReminderScheduler(FlutterLocalNotificationsPlugin()).scheduleAll([
      _item('En retard', DateTime(2020)),
      _item('Hiver', DateTime(year, 1, 15)),
      _item('Été', DateTime(year, 7, 15)),
    ]);

    expect(calls.map((call) => call.method), ['cancelAll', 'zonedSchedule', 'zonedSchedule']);
    final scheduled = [
      for (final call in calls.skip(1))
        DateTime.parse('${(call.arguments as Map)['scheduledDateTime']}Z').toLocal(),
    ];
    expect((calls.last.arguments as Map)['timeZoneName'], 'Etc/UTC');
    expect(scheduled, [DateTime(year, 1, 15, 9), DateTime(year, 7, 15, 9)]);
  });

  test('overlapping calls run one after the other, so the last one wins', () async {
    final scheduler = ReminderScheduler(FlutterLocalNotificationsPlugin());
    final due = DateTime(DateTime.now().year + 1, 1, 15);

    await Future.wait([
      scheduler.scheduleAll([_item('A', due), _item('B', due)]),
      scheduler.scheduleAll([_item('C', due)]),
    ]);

    expect(
      calls.map((call) => call.method == 'cancelAll' ? 'cancelAll' : (call.arguments as Map)['body']),
      ['cancelAll', 'A', 'B', 'cancelAll', 'C'],
    );
  });
}
