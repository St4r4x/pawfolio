import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/notices.dart';
import 'package:pawfolio/notifications/notice_tap.dart';
import 'package:pawfolio/notifications/reminder_scheduler.dart';
import 'package:pawfolio/reminders.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import '../due_item.dart';

void main() {
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  const question = 'requestNotificationsPermission';
  final calls = <MethodCall>[];

  /// The ids of the notifications that show.
  final shown = <int>[];

  /// Those still to come, by their ids.
  final pending = <int, Map<dynamic, dynamic>>{};
  var canBeExact = true;
  bool? accepts;

  setUp(() {
    canBeExact = true;
    TestWidgetsFlutterBinding.ensureInitialized();
    tzdata.initializeTimeZones();
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls.clear();
    shown.clear();
    pending.clear();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'zonedSchedule':
              pending[call.arguments['id'] as int] = call.arguments as Map;
            case 'cancel':
              pending.remove(call.arguments['id']);
            case 'cancelAll':
              pending.clear();
          }
          return switch (call.method) {
            'initialize' => true,
            'canScheduleExactNotifications' => canBeExact,
            'requestNotificationsPermission' => accepts,
            'getActiveNotifications' => [
              for (final id in shown) {'id': id},
            ],
            'pendingNotificationRequests' => [
              for (final MapEntry(key: id, value: one) in pending.entries)
                if (!shown.contains(id))
                  {
                    'id': id,
                    for (final field in ['title', 'body', 'payload']) field: one[field],
                  },
            ],
            _ => null,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('goes on when a time comes while scheduling', () async {
    final year = DateTime.now().year + 1;
    // A second before nine, then right after.
    final times = [DateTime(year, 1, 15, 8, 59, 59)];
    await ReminderScheduler(
      FlutterLocalNotificationsPlugin(),
      now: () => times.length > 1 ? times.removeAt(0) : times.single,
    ).scheduleAll([dueItem('Rage', DateTime(year, 1, 15))], const NoticeChoices());
    expect(calls.where((call) => call.method == 'zonedSchedule'), hasLength(2));

    calls.clear();
    times.add(DateTime(year, 1, 15, 9, 0, 1));
    await ReminderScheduler(
      FlutterLocalNotificationsPlugin(),
      now: () => times.length > 1 ? times.removeAt(0) : times.single,
    ).scheduleAll([dueItem('Rage', DateTime(year, 1, 15))], const NoticeChoices());
    expect(
      [
        for (final call in calls.where((call) => call.method == 'zonedSchedule'))
          DateTime.parse('${(call.arguments as Map)['scheduledDateTime']}Z').toLocal(),
      ],
      // A little late rather than never.
      [DateTime(year, 1, 15, 9, 0, 3), DateTime(year, 1, 18, 9)],
    );
  });

  test('schedules at 9:00 device time and skips dates already past', () async {
    final year = DateTime.now().year + 1;
    await ReminderScheduler(FlutterLocalNotificationsPlugin()).scheduleAll([
      dueItem('En retard', DateTime(2020)),
      dueItem('Hiver', DateTime(year, 1, 15)),
      dueItem('Été', DateTime(year, 7, 15)),
    ], const NoticeChoices());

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
    ], const NoticeChoices());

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
      const NoticeChoices(
        times: {
          NoticeKind.care: NoticeTimes(
            dayBefore: TimeOfDay(hour: 20, minute: 30),
            sameDay: TimeOfDay(hour: 7, minute: 0),
          ),
          NoticeKind.appointment: NoticeTimes(),
        },
      ),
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

  test('has the buttons for what is left to do', () async {
    final due = DateTime(DateTime.now().year + 1, 1, 15);
    await ReminderScheduler(FlutterLocalNotificationsPlugin()).scheduleAll([
      dueItem('Rage', due, recordId: 'v1'),
      dueItem('Pesée', due, petId: 'p2', source: ReminderSource.weighing, recordId: 'p2'),
      dueItem('Contrôle', due, petId: 'p3', source: ReminderSource.vetVisit, recordId: 'r1'),
    ], const NoticeChoices());

    final buttons = <String, (List<Object?>, Object?)>{
      for (final call in calls)
        if (call.method == 'zonedSchedule')
          if (call.arguments case final Map arguments)
            arguments['body'] as String: (
              [
                for (final action in (arguments['platformSpecifics'] as Map)['actions'] as List)
                  '${action['id']}: ${action['title']}, ${action['showsUserInterface']}',
              ],
              arguments['payload'],
            ),
    };
    expect(buttons['Rage']!.$1, ['done: Fait, true', 'postpone: Reporter, true']);
    expect(buttons['Rage']!.$2, '[{"source":"vaccination","record":"v1"}]');
    expect(buttons['Pesée']!.$1, ['done: Peser, true', 'postpone: Reporter, true']);
    expect(buttons["Aujourd'hui : Contrôle"]!.$1, isEmpty);
  });

  test('overlapping calls run one after the other, so the last one wins', () async {
    final scheduler = ReminderScheduler(FlutterLocalNotificationsPlugin());
    final due = DateTime(DateTime.now().year + 1, 1, 15);

    await Future.wait([
      scheduler.scheduleAll([
        dueItem('A', due),
        dueItem('B', due, petId: 'p2'),
      ], const NoticeChoices()),
      scheduler.scheduleAll([dueItem('C', due)], const NoticeChoices()),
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

  test('leaves alone what shows and nobody has seen, unless it was done since', () async {
    final scheduler = ReminderScheduler(FlutterLocalNotificationsPlugin());
    final due = DateTime(DateTime.now().year + 1, 1, 15);
    final rabies = dueItem('Rage', due, recordId: 'v1');
    final dewormer = dueItem('Milbemax', due, recordId: 't1', petId: 'p2');
    final both = dueItem('Typhus', due, recordId: 'v2', petId: 'p2');
    await scheduler.scheduleAll([rabies, dewormer, both], const NoticeChoices());
    int idOf(String body) =>
        calls
                .firstWhere(
                  (call) => call.method == 'zonedSchedule' && call.arguments['body'] == body,
                )
                .arguments['id']
            as int;
    // The last one is from an older version of the app.
    shown.addAll([idOf('Rage'), idOf('Milbemax · Typhus'), 3]);

    Future<List<int>> cancelledWith(List<DueItem> items) async {
      calls.clear();
      await scheduler.scheduleAll(items, const NoticeChoices(), seen: false);
      expect([for (final call in calls) call.method], isNot(contains('cancelAll')));
      final cancelled = [
        for (final call in calls)
          if (call.method == 'cancel' && shown.contains(call.arguments['id']))
            call.arguments['id'] as int,
      ];
      shown.removeWhere(cancelled.contains);
      return cancelled;
    }

    final rabiesId = shown[0];
    final togetherId = shown[1];
    expect(await cancelledWith([rabies, dewormer, both]), isEmpty);
    // One of the two is left to do.
    expect(await cancelledWith([rabies, both]), isEmpty);
    // Put off: it is announced again then.
    expect(
      await cancelledWith([dueItem('Rage', DateTime(due.year, 2), recordId: 'v1'), both]),
      [rabiesId],
    );
    expect(await cancelledWith([]), [togetherId]);
    expect(shown, [3]);
  });

  test('out of sight, only touches what changes, as Android may stop it halfway', () async {
    final scheduler = ReminderScheduler(FlutterLocalNotificationsPlugin());
    final due = DateTime(DateTime.now().year + 1, 1, 15);
    final rabies = dueItem('Rage', due, recordId: 'v1');
    final typhus = dueItem('Typhus', due, recordId: 'v2', petId: 'p2');
    final tablets = DueItem.nextDose(
      Treatment(
        id: 't1',
        petId: 'p1',
        type: 'other',
        name: 'Cardalis',
        dateGiven: inDays(0),
        doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
      ),
      petName: 'Rex',
    )!;
    Future<List<String>> changesWith(List<DueItem> items) async {
      calls.clear();
      await scheduler.scheduleAll(items, const NoticeChoices(), seen: false);
      return [
        for (final call in calls)
          if (call.method == 'zonedSchedule')
            '+ ${call.arguments['body']}'
          else if (call.method.startsWith('cancel'))
            call.method,
      ];
    }

    // A treatment for life: as many as there can be, and the one that asks to open the app.
    expect(await changesWith([rabies, typhus, tablets]), hasLength(greaterThan(40)));
    final before = {...pending};
    expect(await changesWith([rabies, typhus, tablets]), isEmpty);
    expect(pending, before);

    // Done by someone else: the other pet takes its number, before anything goes away.
    expect(await changesWith([typhus, tablets]), [
      '+ Typhus',
      '+ 3 jours de retard : Typhus',
      'cancel',
      'cancel',
    ]);
    expect(pending, hasLength(before.length - 2));

    // Put off.
    final later = dueItem('Typhus', DateTime(due.year, 2), recordId: 'v2', petId: 'p2');
    expect(await changesWith([later, tablets]), [
      '+ Typhus',
      '+ 3 jours de retard : Typhus',
      'cancel',
      'cancel',
    ]);
    // What the app says once open doesn't depend on what was there.
    final left = {...pending};
    await scheduler.scheduleAll([later, tablets], const NoticeChoices());
    expect(pending.keys.toSet(), left.keys.toSet());
  });

  test('out of sight, leaves alone what Android is about to show', () async {
    final due = DateTime(DateTime.now().year + 1, 1, 15);
    var now = DateTime(due.year, 1, 15, 8, 50);
    final scheduler = ReminderScheduler(FlutterLocalNotificationsPlugin(), now: () => now);
    final rabies = dueItem('Rage', due, recordId: 'v1');
    final dewormer = dueItem('Milbemax', due, recordId: 't1', petId: 'p2');
    Future<void> checkAt(int hour, int minute, List<DueItem> items, {int day = 15}) {
      now = DateTime(due.year, 1, day, hour, minute);
      return scheduler.scheduleAll(items, const NoticeChoices(), seen: false);
    }

    List<String> today() => [
      for (final one in pending.values)
        if (!(one['body'] as String).contains('retard')) one['body'] as String,
    ];

    await checkAt(8, 50, [rabies, dewormer]);
    expect(today(), ['Rage', 'Milbemax']);
    // Planned for nine: Android has until ten.
    await checkAt(9, 20, [rabies, dewormer]);
    expect(today(), ['Rage', 'Milbemax']);
    // Done by someone else in the meantime, even if it was only found out the second time.
    await checkAt(9, 40, [dewormer]);
    expect(today(), ['Milbemax']);
    // It never came: the next one says the same.
    await checkAt(9, 20, [dewormer], day: 16);
    expect(today(), isEmpty);
    expect(pending, hasLength(1));
  });

  test('never takes the place of a notification that shows', () async {
    final scheduler = ReminderScheduler(FlutterLocalNotificationsPlugin());
    final year = DateTime.now().year + 1;
    Future<Set<int>> idsFor(DateTime due) async {
      calls.clear();
      await scheduler.scheduleAll([dueItem('A', due), dueItem('B', due, petId: 'p2')], const NoticeChoices());
      return {
        for (final call in calls)
          if (call.method == 'zonedSchedule') call.arguments['id'] as int,
      };
    }

    final ids = [...await idsFor(DateTime(year, 1, 15)), ...await idsFor(DateTime(year, 1, 16))];
    expect(ids.toSet(), hasLength(8));
    expect(ids.every((id) => id >= 0 && id < 1 << 31), isTrue);
  });

  group('a tapped notification', () {
    final opened = <NoticeTap?>[];
    const button = {
      'notificationId': 0,
      'notificationResponseType': 1,
      'actionId': 'done',
      'payload': '[{"source":"treatment","record":"t1","day":"2026-12-25","number":1}]',
    };
    final isDose = isA<NoticeTap>()
        .having((tap) => tap.action, 'action', NoticeAction.done)
        .having((tap) => tap.subjects, 'subjects', [
          (
            source: ReminderSource.treatment,
            recordId: 't1',
            dose: (day: DateTime(2026, 12, 25), number: 1),
            due: null,
          ),
        ]);

    Future<void> start({
      required bool byNotification,
      Map<String, Object?> response = const {'notificationId': 0, 'notificationResponseType': 0},
    }) async {
      opened.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => switch (call.method) {
          'initialize' => true,
          'getNotificationAppLaunchDetails' => {
            'notificationLaunchedApp': byNotification,
            'notificationResponse': response,
          },
          _ => null,
        },
      );
      await ReminderScheduler(FlutterLocalNotificationsPlugin()).init(onOpened: opened.add);
    }

    test('is reported when it started the app', () async {
      await start(byNotification: true);
      expect(opened, [null]);
    });

    test('says which button was, and about what', () async {
      await start(byNotification: true, response: button);
      expect(opened, [isDose]);
    });

    test('is still understood when an older version of the app scheduled it', () async {
      await start(
        byNotification: true,
        response: {
          ...button,
          'payload': '{"source":"treatment","record":"t1","day":"2026-12-25","number":1}',
        },
      );
      expect(opened, [isDose]);
    });

    test('only opens the app when it can not be understood', () async {
      for (final payload in [null, '', '[{"source":"new"}]']) {
        await start(byNotification: true, response: {...button, 'payload': payload});
        expect(opened, [null], reason: payload);
      }
    });

    test('is reported when the app was already there', () async {
      await start(byNotification: false);
      expect(opened, isEmpty);

      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(
          const MethodCall('didReceiveNotificationResponse', button),
        ),
        (_) {},
      );
      expect(opened, [isDose]);
    });
  });

  test('tells whether there is anything to announce, without asking for anything', () async {
    final scheduler = ReminderScheduler(FlutterLocalNotificationsPlugin());
    final due = DateTime(DateTime.now().year + 1, 1, 15);

    await scheduler.init(onOpened: (_) {});
    expect(await scheduler.scheduleAll([], const NoticeChoices()), isFalse);
    expect(await scheduler.scheduleAll([dueItem('En retard', DateTime(2020))], const NoticeChoices()), isFalse);
    expect(await scheduler.scheduleAll([dueItem('A', due)], const NoticeChoices()), isTrue);
    expect([for (final call in calls) call.method], isNot(contains(question)));
  });

  test('has Android ask, and says what the answer was', () async {
    final scheduler = ReminderScheduler(FlutterLocalNotificationsPlugin());
    for (accepts in [true, false]) {
      expect(await scheduler.askForPermission(), accepts);
    }
    expect(calls.where((call) => call.method == question), hasLength(2));
  });

  test('announces what is due at once for a pet in one notification', () async {
    final year = DateTime.now().year + 1;
    final due = DateTime(year, 1, 15);
    await ReminderScheduler(FlutterLocalNotificationsPlugin()).scheduleAll([
      dueItem('Rage', DateTime(year, 1, 12), recordId: 'v1'),
      dueItem('Typhus', due, recordId: 'v2', petId: 'p2', petName: 'Mia'),
      dueItem('Milbemax', due, source: ReminderSource.treatment, recordId: 't1'),
      dueItem('Contrôle', due, source: ReminderSource.vetVisit, recordId: 'r1'),
    ], const NoticeChoices());

    final notifications = [
      for (final call in calls)
        if (call.method == 'zonedSchedule')
          if (call.arguments case final Map arguments)
            if (DateTime.parse('${arguments['scheduledDateTime']}Z').toLocal() ==
                DateTime(year, 1, 15, 9))
              arguments,
    ];
    expect([for (final notification in notifications) notification['title']], ['Rex', 'Mia']);
    final rex = notifications.first;
    expect(rex['body'], "Milbemax · 3 jours de retard : Rage · Aujourd'hui : Contrôle");
    final specifics = rex['platformSpecifics'] as Map;
    expect(
      (specifics['styleInformation'] as Map)['bigText'],
      "Milbemax\n3 jours de retard : Rage\nAujourd'hui : Contrôle",
    );
    // Each has its own form.
    expect(specifics['actions'], isEmpty);
  });

  test('ticks at once the doses due together, and is on time for them', () async {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    DueItem course(String id, String name, List<int> hours) => DueItem.nextDose(
      Treatment(
        id: id,
        petId: 'p1',
        type: 'other',
        name: name,
        amount: '1 comprimé',
        dateGiven: DateTime(tomorrow.year, tomorrow.month, tomorrow.day),
        lastDay: DateTime(tomorrow.year, tomorrow.month, tomorrow.day),
        doseTimes: [for (final hour in hours) TimeOfDay(hour: hour, minute: 0)],
      ),
      petName: 'Rex',
    )!;
    final heart = course('t1', 'Cardalis', [8, 20]);
    final water = course('t2', 'Furosémide', [8]);
    final rabies = dueItem('Rage', DateTime(tomorrow.year, tomorrow.month, tomorrow.day));

    Future<List<Map<Object?, Object?>>> scheduled() async {
      calls.clear();
      await ReminderScheduler(
        FlutterLocalNotificationsPlugin(),
      ).scheduleAll([heart, water, rabies], const NoticeChoices());
      return [
        for (final call in calls)
          if (call.method == 'zonedSchedule') call.arguments as Map,
      ];
    }

    Object? modeOf(Map<Object?, Object?> notification) =>
        (notification['platformSpecifics']! as Map)['scheduleMode'];

    final byBody = {for (final one in await scheduled()) one['body']: one};
    final morning = byBody['À donner à 8 h : Cardalis, 1 comprimé · Furosémide, 1 comprimé']!;
    final specifics = morning['platformSpecifics']! as Map;
    expect((specifics['actions'] as List).single['title'], 'Tout est donné');
    // Makes room for the one that asks again.
    expect(specifics['timeoutAfter'], const Duration(minutes: 30).inMilliseconds);
    final again =
        byBody['Oublié ? À donner à 8 h : Cardalis, 1 comprimé · Furosémide, 1 comprimé']!;
    // Until the evening's, though the other treatment is only given in the morning.
    expect(
      (again['platformSpecifics']! as Map)['timeoutAfter'],
      const Duration(hours: 11, minutes: 30).inMilliseconds,
    );
    expect(modeOf(again), 'exactAllowWhileIdle');
    // The same doses, and the same button.
    expect(again['payload'], morning['payload']);
    expect(again['id'], isNot(morning['id']));
    expect(modeOf(morning), 'exactAllowWhileIdle');
    expect(modeOf(byBody['Rage']!), 'inexactAllowWhileIdle');

    final tap = NoticeTap.parse(action: 'done', payload: morning['payload'] as String?)!;
    expect([heart, water].where(tap.isAbout), hasLength(2));
    expect(tap.isAbout(rabies), isFalse);

    // Not allowed to be on time: late is still better than never.
    canBeExact = false;
    expect({for (final one in await scheduled()) modeOf(one)}, {'inexactAllowWhileIdle'});
  });

  test('announces each dose at its time, then asks to open the app again', () async {
    final now = DateTime.now();
    DateTime at(int days, int hour, [int minute = 0]) =>
        DateTime(now.year, now.month, now.day + days, hour, minute);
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
      const NoticeChoices(times: {NoticeKind.care: NoticeTimes()}),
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
    expect(scheduled[1], (at(1, 8, 30), 'Rex', 'Oublié ? À donner à 8 h : Cardalis, ½ comprimé'));
    expect(scheduled[2], (at(1, 20), 'Rex', 'À donner à 20 h : Cardalis, ½ comprimé'));
    // The morning's doesn't stay next to the evening's: that would be two to give.
    Duration shownFor(int index) => Duration(
      milliseconds: (notifications[index]['platformSpecifics'] as Map)['timeoutAfter'] as int,
    );
    expect(shownFor(0), at(1, 8, 30).difference(at(1, 8)));
    expect(shownFor(1), at(1, 20).difference(at(1, 8, 30)));
    expect(shownFor(3), at(2, 8).difference(at(1, 20, 30)));
    // Each says which dose it is, for the button not to tick another.
    NoticeTap tapOn(int index) =>
        NoticeTap.parse(action: 'done', payload: notifications[index]['payload'] as String?)!;
    expect(tapOn(2).subjects.single.dose, (day: at(1, 0), number: 1));
    expect(tapOn(0).isAbout(course), isTrue);
    expect(tapOn(1).isAbout(course), isTrue);
    expect(tapOn(2).isAbout(course), isFalse);
    // The first ones are announced again. Twice as many would take twice as long.
    expect(scheduled, hasLength(29 * 2 + 40 + 1));
    expect(scheduled.last, (
      at(30, 8),
      'Un traitement est en cours',
      'Ouvre Pawfolio pour continuer à recevoir ses rappels.',
    ));
  });
}
