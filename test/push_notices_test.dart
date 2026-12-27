import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/notices.dart';
import 'package:pawfolio/push_notices.dart';
import 'package:pawfolio/reminders.dart';

import 'due_item.dart';

void main() {
  final now = DateTime(2026, 12, 24, 7);

  Treatment course({DateTime? lastDay, double? stock}) => Treatment(
    id: 't1',
    petId: 'p1',
    type: 'other',
    name: 'Amoxicilline',
    dateGiven: DateTime(2026, 12, 24),
    doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
    lastDay: lastDay,
    stock: stock,
  );

  test('say when, in the time of this phone, and what each part is about', () {
    final [day, late, evening] = pushNotices(
      [
        dueItem('Rage', DateTime(2026, 12, 26), recordId: 'v1'),
        dueItem(
          'Contrôle',
          DateTime(2026, 12, 26),
          time: const TimeOfDay(hour: 14, minute: 30),
          source: ReminderSource.vetVisit,
          recordId: 'c1',
        ),
      ],
      const NoticeChoices(),
      now: now,
    );

    expect(evening['at'], DateTime(2026, 12, 25, 18).toUtc().toIso8601String());
    expect(evening['title'], 'Rex');
    expect(evening['parts'], [
      {
        'day': 'Demain à 14 h 30',
        'text': 'Contrôle',
        'pet': 'p1',
        'source': 'vet_visit',
        'record': 'c1',
        'due': '2026-12-26',
        'number': null,
        'stock': null,
      },
    ]);
    expect(day['at'], DateTime(2026, 12, 26, 9).toUtc().toIso8601String());
    expect(day['until'], isNull);
    expect(
      [for (final part in day['parts'] as List) ((part as Map)['day'], part['text'])],
      [(null, 'Rage'), ("Aujourd'hui à 14 h 30", 'Contrôle')],
    );
    // What nobody has done yet.
    expect(late['at'], DateTime(2026, 12, 29, 9).toUtc().toIso8601String());
  });

  test('say until when a dose can be given, and which one it is', () {
    final item = DueItem.nextDose(
      course(lastDay: DateTime(2026, 12, 24)),
      petName: 'Rex',
      now: now,
    )!;
    final [morning, again, evening, _] = pushNotices([item], const NoticeChoices(), now: now);

    expect(morning['at'], DateTime(2026, 12, 24, 8).toUtc().toIso8601String());
    expect((morning['parts'] as List).single, containsPair('number', 0));
    // The server doesn't send it if that same dose was ticked in between.
    expect(morning['until'], again['at']);
    expect(again['until'], evening['at']);
    expect((again['parts'] as List).single, {
      ...(morning['parts'] as List).single as Map,
      'day': 'Oublié ? À donner à 8 h',
    });
    expect((evening['parts'] as List).single, {
      'day': 'À donner à 20 h',
      'text': 'Amoxicilline',
      'pet': 'p1',
      'source': 'treatment',
      'record': 't1',
      'due': '2026-12-24',
      'number': 1,
      'stock': null,
    });
  });

  test('say how much was left of what is to be bought', () {
    final item = DueItem.restock(course(stock: 6), petName: 'Rex', now: now)!;
    final notices = pushNotices([item], const NoticeChoices(), now: now);
    expect(notices, isNotEmpty);
    for (final notice in notices) {
      expect((notice['parts'] as List).single, containsPair('stock', 6));
    }
  });

  test('ask to open the app before a treatment for life falls silent', () {
    final item = DueItem.nextDose(course(), petName: 'Rex', now: now)!;
    final last = pushNotices([item], const NoticeChoices(), now: now).last;
    expect(last['title'], pausedTitle);
    // About nothing that someone could have done.
    expect(last['parts'], [
      {'day': null, 'text': pausedText},
    ]);
  });
}
