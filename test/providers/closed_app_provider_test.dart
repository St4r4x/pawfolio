import 'dart:async';

import 'package:flutter/material.dart' show AppLifecycleState, TimeOfDay;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:pawfolio/doses.dart';
import 'package:pawfolio/models/care_routine.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/notices.dart';
import 'package:pawfolio/notifications/notice_tap.dart';
import 'package:pawfolio/notifications/reminder_scheduler.dart';
import 'package:pawfolio/providers/closed_app_provider.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/offline_provider.dart';
import 'package:pawfolio/providers/outbox_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/providers/reminders_widget_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/reminders_widget.dart';
import 'package:pawfolio/repositories/change.dart';
import 'package:pawfolio/repositories/outbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../due_item.dart';
import '../fake_records.dart';

class _FakeScheduler implements ReminderScheduler {
  final runs = <List<String>>[];

  /// Whether the user had the reminders in front of them, each time.
  final seen = <bool>[];

  @override
  Future<bool> scheduleAll(
    List<DueItem> items,
    NoticeChoices notices, {
    bool seen = true,
  }) async {
    this.seen.add(seen);
    runs.add([for (final item in items) item.label]);
    return items.isNotEmpty;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeWidget implements RemindersWidget {
  /// The titles and dates shown each time, or null when signed out.
  final shown = <List<(String, DateTime)>?>[];

  final checks = <DateTime?>[];

  @override
  Future<void> checkAt(DateTime? at) async => checks.add(at);

  @override
  Future<void> show(List<DueItem>? items) async =>
      shown.add(items == null ? null : [for (final item in items) (item.label, item.dueDate)]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeRecords records;
  late _FakeScheduler scheduler;
  late _FakeWidget widget;
  late ProviderContainer container;

  /// Noted without a connection, and whether there is one now.
  late List<Change> sent;
  late bool isConnected;
  String? userId;
  Object? failure;

  /// Instead of [reminders].
  List<DueItem>? others;

  /// From the records, as the server works them out.
  List<DueItem> reminders() => [
    for (final treatment in records.treatments.rows)
      if (treatment.isCourse)
        ?DueItem.nextDose(treatment, petName: 'Rex')
      else if (treatment.nextDueDate case final due?
          when !records.treatments.renewed.contains(treatment.id))
        dueItem(treatment.name, due, source: ReminderSource.treatment, recordId: treatment.id),
    for (final routine in records.routines.rows) DueItem.routine(routine, petName: 'Rex'),
  ];

  Treatment dewormer({List<TimeOfDay> doseTimes = const [], DateTime? lastDay}) => Treatment(
    id: 't1',
    petId: 'p1',
    type: 'dewormer',
    name: 'Milbemax',
    amount: '2 comprimés',
    notes: 'Il a vomi',
    dateGiven: inDays(-90),
    nextDueDate: inDays(0),
    doseTimes: doseTimes,
    lastDay: lastDay,
  );

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    sent = [];
    isConnected = true;
    userId = 'u1';
    failure = null;
    others = null;
    records = FakeRecords();
    scheduler = _FakeScheduler();
    widget = _FakeWidget();
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        ...records.overrides,
        currentUserIdProvider.overrideWith((ref) => Stream.value(userId)),
        reminderSchedulerProvider.overrideWithValue(scheduler),
        remindersWidgetProvider.overrideWithValue(widget),
        outboxProvider.overrideWithValue(
          Outbox(
            userId: () => userId,
            send: (change) async {
              if (!isConnected) throw ClientException('no network');
              sent.add(change);
              return null;
            },
            isOffline: () => !isConnected,
            onCount: (_) {},
            onSent: (_) async {},
            onTwice: (_, _) async {},
            onRefused: (_, _) async {},
            onCaughtUp: () {},
          ),
        ),
        upcomingRemindersProvider.overrideWith((ref) async {
          // As the real one, it waits for another one.
          await ref.watch(currentUserIdProvider.future);
          return failure == null ? others ?? reminders() : throw failure!;
        }),
      ],
    );
    addTearDown(container.dispose);
  });

  String subjectOf(DueItem item) => NoticeTap.payloadOf([(item: item, dose: item.dose)]);

  test('a treatment is given again, and due after the same interval', () async {
    records.treatments.rows.add(dewormer());

    expect(await tickFromWidget(container, subjectOf(reminders().single)), WidgetTick.done);

    final again = records.treatments.rows.singleWhere((treatment) => treatment.id != 't1');
    expect(
      (again.petId, again.type, again.name, again.amount, again.notes),
      ('p1', 'dewormer', 'Milbemax', '2 comprimés', null),
    );
    expect(again.dateGiven.difference(inDays(0)).inHours, lessThan(24));
    expect(again.nextDueDate, renewedDueDate(given: inDays(-90), due: inDays(0), doneOn: inDays(0)));
    // The widget and the notifications know it at once.
    expect(widget.shown.single, [('Milbemax', again.nextDueDate!)]);
    expect(scheduler.runs.single, ['Milbemax']);
  });

  test('a dose is ticked, and the next one takes its place', () async {
    records.treatments.rows.add(
      Treatment(
        id: 't2',
        petId: 'p1',
        type: 'other',
        name: 'Cardalis',
        dateGiven: inDays(-3),
        doseTimes: const [TimeOfDay(hour: 0, minute: 0)],
      ),
    );
    final due = reminders().single;

    expect(await tickFromWidget(container, subjectOf(due)), WidgetTick.done);
    expect(records.treatments.rows.single.isGiven(due.dose!), isTrue);
    expect(widget.shown.single, [('Cardalis', inDays(1))]);
  });

  test('a routine is noted once, and by whom', () async {
    records.routines.rows.add(
      CareRoutine(
        id: 'c1',
        petId: 'p1',
        kind: CareKind.litter,
        rhythm: (every: 1, unit: CareUnit.week),
        dueFrom: inDays(-2),
      ),
    );
    final subject = subjectOf(reminders().single);

    expect(await tickFromWidget(container, subject), WidgetTick.done);
    final done = records.routines.rows.single;
    expect((done.doneOn, done.doneBy), (inDays(0), 'u1'));
    expect(widget.shown.single, [('Litière', inDays(7))]);

    // The same button again, on a widget that was not told: next week's is not for today.
    await records.routines.setLastTime('c1', (on: inDays(-1), by: 'u2'));
    expect(await tickFromWidget(container, subject), WidgetTick.done);
    expect(records.routines.rows.single.doneBy, 'u2');
  });

  test('what someone else has done in the meantime only goes away', () async {
    records.treatments.rows.add(dewormer());
    final subject = subjectOf(reminders().single);
    records.treatments.rows.clear();

    expect(await tickFromWidget(container, subject), WidgetTick.done);
    expect(records.treatments.rows, isEmpty);
    expect(widget.shown.single, isEmpty);
  });

  test('says so without a connection, and notes nothing', () async {
    records.treatments.rows.add(dewormer());
    final subject = subjectOf(reminders().single);

    failure = ClientException('no network');
    expect(await tickFromWidget(container, subject), WidgetTick.offline);
    failure = Exception('boom');
    expect(await tickFromWidget(container, subject), WidgetTick.failed);
    expect(records.treatments.rows, hasLength(1));
    expect(widget.shown, isEmpty);
  });

  test('leaves to the app what takes more than a tap', () async {
    // A treatment to start again for days.
    records.treatments.rows.add(
      dewormer(doseTimes: const [TimeOfDay(hour: 8, minute: 0)], lastDay: inDays(-80)),
    );
    final due = dueItem(
      'Milbemax',
      inDays(0),
      source: ReminderSource.treatment,
      recordId: 't1',
    );
    others = [due, dueItem('Rage', inDays(0))];

    expect(await tickFromWidget(container, subjectOf(due)), WidgetTick.failed);
    expect(await tickFromWidget(container, subjectOf(dueItem('Rage', inDays(0)))), WidgetTick.failed);
    expect(await tickFromWidget(container, 'illisible'), WidgetTick.failed);
    expect(records.treatments.rows, hasLength(1));
  });

  group('while the app is closed, the phone', () {
    test('hears of what the household did, and when to ask again', () async {
      records.treatments.rows.add(dewormer());
      others = [];

      expect(await checkOnHousehold(container), isTrue);
      expect(widget.shown.single, isEmpty);
      expect(scheduler.runs.single, isEmpty);
      expect(widget.checks.single!.difference(DateTime.now()).inHours, 23);
    });

    test('keeps what it announced, as nobody has seen it', () async {
      final binding = TestWidgetsFlutterBinding.instance
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
      addTearDown(() => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));

      await checkOnHousehold(container);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await checkOnHousehold(container);
      expect(scheduler.seen, [false, true]);
    });

    test('sends what was noted without a connection, or says that it is still there', () async {
      final outbox = container.read(outboxProvider);
      isConnected = false;
      final change = Change.delete('expenses', {'id': 'e1'});
      await outbox.save(change);
      expect(await checkOnHousehold(container), isFalse);

      isConnected = true;
      expect(await checkOnHousehold(container), isTrue);
      expect(sent.single.table, 'expenses');
    });

    test('waits for the server rather than use its copy', () async {
      records.treatments.rows.add(dewormer());
      container.read(copyDateProvider.notifier).report(DateTime(2026));
      Timer(const Duration(milliseconds: 500), () {
        records.treatments.rows.clear();
        container.read(copyDateProvider.notifier).report(null);
      });

      expect(await checkOnHousehold(container), isTrue);
      expect(widget.shown.single, isEmpty);
    });

    test('leaves alone what is planned when the server is out of reach', () async {
      records.treatments.rows.add(dewormer());
      container.read(copyDateProvider.notifier).report(DateTime(2026));

      expect(await checkOnHousehold(container, patience: const Duration(seconds: 1)), isTrue);
      expect(scheduler.runs, isEmpty);
      expect(widget.shown, isEmpty);
      // It tries again before the next one.
      expect(widget.checks.single, isNotNull);
    });

    test('announces nothing any more once signed out', () async {
      userId = null;
      expect(await checkOnHousehold(container), isTrue);
      expect(widget.shown, [null]);
      expect(widget.checks, [null]);
      expect(scheduler.runs.single, isEmpty);
    });
  });

  test('empties the widget once signed out', () async {
    records.treatments.rows.add(dewormer());
    userId = null;

    expect(await tickFromWidget(container, subjectOf(reminders().single)), WidgetTick.done);
    expect(widget.shown, [null]);
    expect(records.treatments.rows, hasLength(1));
  });
}
