import 'dart:convert';

import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/calendar_feed.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/notices.dart';
import 'package:pawfolio/reminders.dart';

import 'due_item.dart';

void main() {
  final now = DateTime(2026, 12, 25, 10);
  final usual = {for (final kind in NoticeKind.values) kind: kind.usual};

  /// The lines of the only event in the feed of [items], put back together.
  List<List<String>> events(List<DueItem> items, {Map<NoticeKind, NoticeTimes>? notices}) {
    final feed = calendarFeed(items, notices ?? usual, now: now).replaceAll('\r\n ', '');
    final events = <List<String>>[];
    for (final line in const LineSplitter().convert(feed)) {
      if (line == 'BEGIN:VEVENT') events.add([]);
      if (events.isNotEmpty) events.last.add(line);
    }
    return events;
  }

  test('a vaccination takes the whole day, with an alert in the morning', () {
    final event = events([dueItem('Rage', DateTime(2027, 1, 12), recordId: 'v1')]).single;

    expect(
      event,
      containsAllInOrder([
        'UID:vaccination-v1@pawfolio',
        'DTSTART;VALUE=DATE:20270112',
        'DURATION:P1D',
        'SUMMARY:Rex : Rage',
        'TRIGGER:PT9H0M',
      ]),
    );
  });

  test('an appointment has its time, and an alert the evening before', () {
    final event = events([
      dueItem(
        'Vaccin annuel',
        DateTime(2027, 1, 12),
        source: ReminderSource.vetVisit,
        time: const TimeOfDay(hour: 14, minute: 30),
      ),
    ]).single;

    expect(event, contains('DTSTART:20270112T143000'));
    expect(event.where((line) => line.startsWith('TRIGGER')), [
      'TRIGGER:-PT20H30M',
      'TRIGGER:-PT5H30M',
    ]);
  });

  test('alerts are read on a clock, even when it changes in between', () {
    // Clocks go forward in the night of March 28th.
    final event = events([
      dueItem(
        'Contrôle',
        DateTime(2027, 3, 28),
        source: ReminderSource.vetVisit,
        time: const TimeOfDay(hour: 9, minute: 0),
      ),
    ]).single;

    expect(event, contains('TRIGGER:-PT15H0M'));
  });

  test('there is no alert for those who want none', () {
    final event = events(
      [dueItem('Rage', DateTime(2027, 1, 12))],
      notices: {NoticeKind.care: const NoticeTimes()},
    ).single;

    expect(event.join('\n'), isNot(contains('VALARM')));
  });

  group('a treatment over several days', () {
    Treatment course({
      DateTime? lastDay,
      Iterable<GivenDose> given = const {},
      int? everyDays,
      List<int> weekdays = const [],
      double? stock,
    }) => Treatment(
      everyDays: everyDays,
      weekdays: weekdays,
      stock: stock,
      id: 't1',
      petId: 'p1',
      type: 'other',
      name: 'Cardalis',
      dateGiven: DateTime(2026, 12, 20),
      amount: '½ comprimé',
      doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
      lastDay: lastDay,
      given: {for (final dose in given) dose: (by: null, at: null)},
    );

    test('comes back every day, from the next dose to the last day', () {
      final both = events([
        DueItem.nextDose(course(lastDay: DateTime(2027, 1, 3)), petName: 'Rex', now: now)!,
      ]);

      // This morning's can still be given, until this evening's.
      expect(both.map((event) => event[1]), [
        'UID:treatment-t1-0@pawfolio',
        'UID:treatment-t1-1@pawfolio',
      ]);
      expect(both.first, contains('DTSTART:20261225T080000'));
      expect(both.first, contains('RRULE:FREQ=DAILY;UNTIL=20270103T235959'));
      expect(both.first, contains(r'SUMMARY:Rex : Cardalis\, ½ comprimé'));
      expect(both.first, contains('TRIGGER:PT0H0M'));
      expect(both.last, contains('DTSTART:20261225T200000'));
    });

    test('comes back on its own days when it skips some', () {
      String? rule(Treatment course) => events([
        DueItem.nextDose(course, petName: 'Rex', now: now)!,
      ]).first.where((line) => line.startsWith('RRULE') || line.startsWith('DTSTART')).join(' ');

      // From the 20th on, one day out of two: the 24th, whose evening dose is over, then
      // the 26th.
      expect(
        rule(course(everyDays: 2)),
        'DTSTART:20261226T080000 RRULE:FREQ=DAILY;INTERVAL=2',
      );
      expect(
        rule(course(weekdays: const [1, 3], lastDay: DateTime(2027, 1, 31))),
        'DTSTART:20261228T080000 RRULE:FREQ=WEEKLY;BYDAY=MO,WE;UNTIL=20270131T235959',
      );
    });

    test('has a line of its own when it has to be bought again', () {
      List<String> restock(double stock) =>
          events([DueItem.restock(course(stock: stock), petName: 'Rex', now: now)!]).single;

      // Until the 14th: said a week before.
      expect(
        restock(40),
        containsAllInOrder([
          'UID:stock-t1@pawfolio',
          'DTSTART;VALUE=DATE:20270107',
          'SUMMARY:Rex : Cardalis à racheter',
          'TRIGGER:PT9H0M',
        ]),
      );
      // Too late for that: two days before, then the day there is none left.
      expect(restock(10), contains('DTSTART;VALUE=DATE:20261228'));
      expect(restock(2), contains('DTSTART;VALUE=DATE:20261226'));
    });

    test('leaves out what was given', () {
      final both = events([
        DueItem.nextDose(
          course(given: {(day: DateTime(2026, 12, 25), number: 0)}),
          petName: 'Rex',
          now: now,
        )!,
      ]);

      final starts = both.expand((event) => event.where((line) => line.startsWith('DTSTART')));
      expect(starts, unorderedEquals(['DTSTART:20261225T200000', 'DTSTART:20261226T080000']));
      // For life.
      expect(both.first, contains('RRULE:FREQ=DAILY'));
    });
  });

  test('lines are cut at 75 bytes, never inside an accent, and end as they should', () {
    final feed = calendarFeed(
      [dueItem('é' * 120, DateTime(2027), petName: 'Rex;\nle grand')],
      usual,
      now: now,
    );

    expect(feed, endsWith('END:VCALENDAR\r\n'));
    for (final line in feed.split('\r\n')) {
      expect(utf8.encode(line).length, lessThanOrEqualTo(75));
    }
    expect(feed.replaceAll('\r\n ', ''), contains('SUMMARY:Rex\\;\\nle grand : ${'é' * 120}\r\n'));
  });
}
