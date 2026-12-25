import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/reminders.dart';

import 'due_item.dart';

void main() {
  final now = DateTime(2024, 6, 15);

  test('keeps overdue vaccinations and treatments, listed first', () {
    final items = [
      dueItem('Vermifuge', DateTime(2024, 6, 15)),
      dueItem('Rage', DateTime(2024, 6, 14)),
    ];
    final result = sortUpcoming(items, now: now);
    expect(result.map((item) => item.label), ['Rage', 'Vermifuge']);
  });

  test('leaves out past appointments but keeps today\'s, whatever the time of day', () {
    final items = [
      dueItem('Hier', DateTime(2024, 6, 14), source: ReminderSource.vetVisit),
      dueItem('Ce matin', DateTime(2024, 6, 15), source: ReminderSource.vetVisit),
    ];
    final result = sortUpcoming(items, now: DateTime(2024, 6, 15, 23));
    expect(result.map((item) => item.label), ['Ce matin']);
  });

  test('puts the same day in order, starting with what has no time', () {
    DueItem visit(String label, int hour) => dueItem(
      label,
      DateTime(2024, 6, 20),
      source: ReminderSource.vetVisit,
      time: TimeOfDay(hour: hour, minute: 30),
    );
    final items = [visit('14 h', 14), visit('8 h', 8), dueItem('Rage', DateTime(2024, 6, 20))];
    final result = sortUpcoming(items, now: now);
    expect(result.map((item) => item.label), ['Rage', '8 h', '14 h']);
  });

  test('sorts remaining items by due date ascending', () {
    final items = [
      dueItem('B', DateTime(2024, 7, 1)),
      dueItem('A', DateTime(2024, 6, 20)),
    ];
    final result = sortUpcoming(items, now: now);
    expect(result.map((item) => item.label), ['A', 'B']);
  });

  test('reminderUrgency classifies an item due yesterday as overdue', () {
    expect(reminderUrgency(DateTime(2024, 6, 14), now: now), ReminderUrgency.overdue);
  });

  // Only meaningful where clocks change: CI runs the suite in Europe/Paris,
  // where 31 March 2024 lasted 23 hours.
  test('reminderUrgency counts calendar days across a clock change', () {
    expect(
      reminderUrgency(DateTime(2024, 4, 1), now: DateTime(2024, 3, 31)),
      ReminderUrgency.soon,
    );
    expect(
      reminderUrgency(DateTime(2024, 3, 31), now: DateTime(2024, 4, 1)),
      ReminderUrgency.overdue,
    );
  });

  test('dueLabel counts days while they are close, then gives the date', () {
    String label(int year, int month, int day) =>
        dueLabel(dueItem('', DateTime(year, month, day)), now: now);

    expect(label(2024, 5, 11), '35 jours de retard');
    expect(label(2024, 6, 14), '1 jour de retard');
    expect(label(2024, 6, 15), "Aujourd'hui");
    expect(label(2024, 6, 16), 'Demain');
    expect(label(2024, 6, 19), 'Dans 4 jours');
    expect(label(2024, 7, 15), 'Dans 30 jours');
    expect(label(2024, 7, 16), '16 juil. 2024');
  });

  test('the time of an appointment follows its day', () {
    DueItem visit(int day) => dueItem(
      'Contrôle',
      DateTime(2024, 6, day),
      source: ReminderSource.vetVisit,
      time: const TimeOfDay(hour: 8, minute: 30),
    );
    expect(dueLabel(visit(15), now: now), "Aujourd'hui à 8 h 30");
    expect(dueLabel(visit(19), now: now), 'Dans 4 jours à 8 h 30');
    expect(shortDueLabel(visit(16), now: now), 'Demain à 8 h 30');
    // The time can wait until the day before.
    expect(shortDueLabel(visit(19), now: now), 'Prévu le 19 juin');
  });

  group('notifications', () {
    List<DateTime> times(DateTime date, {TimeOfDay? time}) =>
        noticeTimes(date, isAppointment: true, time: time);

    test('a vaccination or a treatment is announced on the day', () {
      expect(noticeTimes(DateTime(2024, 6, 20), isAppointment: false), [DateTime(2024, 6, 20, 9)]);
    });

    test('an appointment is also announced the evening before', () {
      final both = [DateTime(2024, 6, 30, 18), DateTime(2024, 7, 1, 9)];
      expect(times(DateTime(2024, 7, 1)), both);
      expect(times(DateTime(2024, 7, 1), time: const TimeOfDay(hour: 14, minute: 0)), both);
      expect(times(DateTime(2024, 7, 1), time: const TimeOfDay(hour: 10, minute: 1)), both);
    });

    test('nothing is said on the day when it could come after the appointment', () {
      for (final time in const [TimeOfDay(hour: 8, minute: 30), TimeOfDay(hour: 10, minute: 0)]) {
        expect(times(DateTime(2024, 6, 20), time: time), [DateTime(2024, 6, 19, 18)]);
      }
    });

    // Only meaningful where clocks change: 31 March 2024 started on winter time.
    test('stay at the same time of day when clocks change', () {
      expect(times(DateTime(2024, 3, 31)), [DateTime(2024, 3, 30, 18), DateTime(2024, 3, 31, 9)]);
    });

    test('the form only speaks of those to come', () {
      String? label(int day, {int? hour, required DateTime now}) => noticesLabel(
        DateTime(2024, 6, day),
        hour == null ? null : TimeOfDay(hour: hour, minute: 0),
        now: now,
      );
      final noon = DateTime(2024, 6, 15, 12);
      expect(label(17, now: noon), 'Rappel la veille vers 18 h et le jour même vers 9 h');
      expect(label(17, hour: 8, now: noon), 'Rappel la veille vers 18 h');
      expect(label(16, now: DateTime(2024, 6, 15, 20)), 'Rappel le jour même vers 9 h');
      expect(label(15, now: noon), isNull);
      expect(label(1, now: noon), isNull);
    });
  });

  test('reminderUrgency classifies a due-today item', () {
    expect(reminderUrgency(DateTime(2024, 6, 15), now: now), ReminderUrgency.today);
  });

  test('reminderUrgency classifies an item due within 7 days as soon', () {
    expect(reminderUrgency(DateTime(2024, 6, 20), now: now), ReminderUrgency.soon);
  });

  test('reminderUrgency classifies an item due after 7 days as later', () {
    expect(reminderUrgency(DateTime(2024, 6, 25), now: now), ReminderUrgency.later);
  });

  test('shortDueLabel fits a pill, and says when an appointment is planned', () {
    String label(DateTime date, [ReminderSource source = ReminderSource.vaccination]) =>
        shortDueLabel(dueItem('Rage', date, source: source), now: now);

    expect(label(DateTime(2024, 5, 11)), '35 j de retard');
    expect(label(DateTime(2024, 6, 15)), "Aujourd'hui");
    expect(label(DateTime(2024, 6, 19)), 'Dans 4 jours');
    expect(label(DateTime(2024, 6, 19), ReminderSource.vetVisit), 'Prévu le 19 juin');
    expect(label(DateTime(2024, 6, 16), ReminderSource.vetVisit), 'Demain');
  });

  group('renewedDueDate keeps the interval of the last time', () {
    DateTime? renewed(DateTime given, DateTime due, DateTime doneOn) =>
        renewedDueDate(given: given, due: due, doneOn: doneOn);

    test('in months, whatever the length of each', () {
      expect(
        renewed(DateTime(2023, 11, 19), DateTime(2024, 11, 19), DateTime(2024, 12, 24)),
        DateTime(2025, 12, 24),
      );
      expect(
        renewed(DateTime(2024, 2), DateTime(2024, 5), DateTime(2024, 5, 4)),
        DateTime(2024, 8, 4),
      );
      // 31 January plus one month is the last day of February.
      expect(
        renewed(DateTime(2023, 1, 31), DateTime(2023, 2, 28), DateTime(2023, 3)),
        DateTime(2023, 4),
      );
      expect(
        renewed(DateTime(2021, 6, 15), DateTime(2024, 6, 15), DateTime(2024, 6, 15)),
        DateTime(2027, 6, 15),
      );
    });

    test('in days otherwise, across a clock change too', () {
      expect(
        renewed(DateTime(2024, 3, 20), DateTime(2024, 4, 4), DateTime(2024, 4, 5)),
        DateTime(2024, 4, 20),
      );
    });

    test('and proposes nothing when there was none', () {
      expect(renewed(DateTime(2024, 5), DateTime(2024, 5), now), isNull);
      expect(renewed(DateTime(2024, 5), DateTime(2024, 4), now), isNull);
    });
  });

  test('postponedDate counts from today when late, from the due date otherwise', () {
    expect(postponedDate(DateTime(2024, 5, 11), 1, now: now), DateTime(2024, 6, 16));
    expect(postponedDate(DateTime(2024, 6, 15), 7, now: now), DateTime(2024, 6, 22));
    expect(postponedDate(DateTime(2024, 6, 19), 1, now: now), DateTime(2024, 6, 20));
  });
}
