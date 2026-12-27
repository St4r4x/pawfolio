import 'dart:convert';

import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/care_routine.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/providers/reminders_widget_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/reminders_widget.dart';

import 'due_item.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('pawfolio/reminders_widget');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('hands over what the Android side reads', () {
    // The names are those of RemindersWidget.kt.
    expect(
      jsonDecode(
        widgetReminders([
          dueItem('Rage', DateTime(2026, 12, 28), recordId: 'v1'),
          dueItem(
            'Contrôle',
            DateTime(2027, 1, 2),
            recordId: 'v1',
            source: ReminderSource.vetVisit,
            time: const TimeOfDay(hour: 8, minute: 30),
          ),
        ]),
      ),
      [
        {
          'label': 'Rage',
          'pet': 'Rex',
          'date': '2026-12-28',
          'time': null,
          'appointment': false,
          'button': 'Fait',
          'one_tap': false,
          'subject': '[{"source":"vaccination","record":"v1"}]',
        },
        {
          'label': 'Contrôle',
          'pet': 'Rex',
          'date': '2027-01-02',
          'time': '8 h 30',
          'appointment': true,
        },
      ],
    );
  });

  test('what is done again and again is said to wait', () {
    final litter = CareRoutine(
      id: 'c1',
      petId: 'p1',
      kind: CareKind.litter,
      rhythm: (every: 1, unit: CareUnit.week),
      dueFrom: DateTime(2026, 12, 28),
    );
    expect(
      jsonDecode(
        widgetReminders([
          DueItem.routine(litter, petName: 'Mia', now: DateTime(2026, 12, 24)),
        ]),
      ),
      [
        {
          'label': 'Litière',
          'pet': 'Mia',
          'date': '2026-12-28',
          'time': null,
          'appointment': false,
          'can_wait': true,
          'button': 'Fait',
          'one_tap': true,
          'subject': '[{"source":"routine","record":"c1","due":"2026-12-28"}]',
        },
      ],
    );
  });

  test('empties the widget once signed out', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });

    await const RemindersWidget().show([]);
    await const RemindersWidget().show(null);

    expect([for (final call in calls) (call.method, call.arguments)], [
      ('show', '[]'),
      ('show', null),
    ]);
  });

  test('is offered only where there is one', () async {
    Future<bool> offered() async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      return container.read(canAddWidgetProvider.future);
    }

    expect(await offered(), isFalse);
    messenger.setMockMethodCallHandler(channel, (call) async => true);
    expect(await offered(), isTrue);
    messenger.setMockMethodCallHandler(channel, (call) async => throw PlatformException(code: 'x'));
    expect(await offered(), isFalse);
  });

  test('says what each button does', () {
    (String?, bool?) button(DueItem item) {
      final row = (jsonDecode(widgetReminders([item])) as List).single as Map<String, dynamic>;
      return (row['button'] as String?, row['one_tap'] as bool?);
    }

    final day = DateTime(2026, 12, 28);
    expect(button(dueItem('Milbemax', day, source: ReminderSource.treatment)), ('Fait', true));
    // They have a form of their own.
    expect(button(dueItem('Rage', day)), ('Fait', false));
    expect(button(dueItem('Pesée', day, source: ReminderSource.weighing)), ('Peser', false));
    expect(button(dueItem('Contrôle', day, source: ReminderSource.vetVisit)), (null, null));
  });

  test('answers the widget, and says what it opened the app for', () async {
    final opened = <String>[];
    final ticked = <String>[];
    Future<void> listen(String? openedFor) async {
      messenger.setMockMethodCallHandler(channel, (call) async => openedFor);
      await const RemindersWidget().listen(
        onTick: (subject) async {
          ticked.add(subject);
          return WidgetTick.offline;
        },
        onCheck: () async => false,
        onOpen: opened.add,
      );
    }

    /// What the Android side gets back.
    Future<Object?> send(String method, [String? subject]) async {
      final answer = await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall(method, subject)),
        null,
      );
      return channel.codec.decodeEnvelope(answer!);
    }

    await listen(null);
    expect(opened, isEmpty);
    expect(await send('tick', 'a'), 'offline');
    expect(await send('check'), false);
    await send('open', 'b');
    await listen('c');
    expect(ticked, ['a']);
    expect(opened, ['b', 'c']);

    // On a phone without that widget.
    messenger.setMockMethodCallHandler(channel, null);
    await const RemindersWidget().listen(
      onTick: (_) async => WidgetTick.done,
      onCheck: () async => true,
    );
  });

  test('says when to check on the household, and to wait for a connection', () async {
    final calls = <(String, Object?)>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add((call.method, call.arguments));
      return null;
    });
    final at = DateTime(2026, 12, 25, 8, 50);
    await const RemindersWidget().checkAt(at);
    await const RemindersWidget().checkAt(null);
    await const RemindersWidget().sendOnceConnected();
    expect(calls, [
      ('checkAt', at.millisecondsSinceEpoch),
      ('checkAt', null),
      ('sendOnceConnected', null),
    ]);
  });

  test('hands over the next doses of a treatment over several days', () {
    final item = DueItem.nextDose(
      Treatment(
        id: 't1',
        petId: 'p1',
        type: 'other',
        name: 'Amoxicilline',
        amount: '1 comprimé',
        dateGiven: DateTime(2026, 12, 24),
        doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
        lastDay: DateTime(2026, 12, 25),
      ),
      petName: 'Rex',
      now: DateTime(2026, 12, 24, 21),
    )!;
    String subject(String day, int number) =>
        '[{"source":"treatment","record":"t1","day":"$day","number":$number}]';
    expect(jsonDecode(widgetReminders([item], now: DateTime(2026, 12, 24, 21))), [
      {
        'label': 'Amoxicilline, 1 comprimé',
        'pet': 'Rex',
        'date': '2026-12-24',
        'time': '20 h',
        'appointment': false,
        'button': 'Donné',
        'one_tap': true,
        'subject': subject('2026-12-24', 1),
        'daily': '8 h et 20 h',
        'days': null,
        'last_day': '2026-12-25',
        'doses': [
          for (final (day, number, time, ready, until) in [
            ('2026-12-24', 1, '20 h', '2026-12-24T17:00', '2026-12-25T08:00'),
            ('2026-12-25', 0, '8 h', '2026-12-25T05:00', '2026-12-25T20:00'),
            ('2026-12-25', 1, '20 h', '2026-12-25T17:00', '2026-12-26T08:00'),
          ])
            {
              'date': day,
              'time': time,
              'subject': subject(day, number),
              'ready': '$ready:00.000',
              'until': '$until:00.000',
            },
        ],
      },
    ]);
  });
}
