import 'dart:convert';

import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
          dueItem('Rage', DateTime(2026, 12, 28)),
          dueItem(
            'Contrôle',
            DateTime(2027, 1, 2),
            source: ReminderSource.vetVisit,
            time: const TimeOfDay(hour: 8, minute: 30),
          ),
        ]),
      ),
      [
        {'label': 'Rage', 'pet': 'Rex', 'date': '2026-12-28', 'time': null, 'appointment': false},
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

  test('hands over what a treatment over several days says once today is over', () {
    final item = DueItem.nextDose(
      Treatment(
        id: 't1',
        petId: 'p1',
        type: 'other',
        name: 'Amoxicilline',
        amount: '1 comprimé',
        dateGiven: DateTime(2026, 12, 24),
        doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
        lastDay: DateTime(2026, 12, 30),
      ),
      petName: 'Rex',
      now: DateTime(2026, 12, 24, 21),
    )!;
    expect(jsonDecode(widgetReminders([item])), [
      {
        'label': 'Amoxicilline, 1 comprimé',
        'pet': 'Rex',
        'date': '2026-12-24',
        'time': '20 h',
        'appointment': false,
        'daily': '8 h et 20 h',
        'last_day': '2026-12-30',
      },
    ]);
  });
}
