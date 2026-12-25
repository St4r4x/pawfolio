import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/date_only.dart';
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

  test('leaves out an appointment an hour after its time', () {
    List<DueItem> at(int hour, int minute) => sortUpcoming([
      dueItem(
        'Contrôle',
        DateTime(2024, 6, 15),
        source: ReminderSource.vetVisit,
        time: const TimeOfDay(hour: 9, minute: 30),
      ),
    ], now: DateTime(2024, 6, 15, hour, minute));
    expect(at(8, 0), hasLength(1));
    // Still in the waiting room.
    expect(at(10, 29), hasLength(1));
    expect(at(10, 30), isEmpty);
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

  group('the next dose', () {
    final course = Treatment(
      id: 't1',
      petId: 'p1',
      type: 'other',
      name: 'Amoxicilline',
      dateGiven: inDays(-1),
      doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
      lastDay: inDays(5),
    );
    DueItem at(int day, int hour, {Set<GivenDose> given = const {}}) => DueItem.nextDose(
      Treatment.fromJson({
        ...course.toInsertJson(),
        'treatment_doses': [
          for (final dose in given) {'day': dateOnly(dose.day), 'number': dose.number},
        ],
      }),
      petName: 'Rex',
      now: DateTime(inDays(day).year, inDays(day).month, inDays(day).day, hour),
    )!;

    test('is due at its time, and says so', () {
      expect(dueLabel(at(0, 9)), "Aujourd'hui à 8 h");
      expect(shortDueLabel(at(0, 21)), "Aujourd'hui à 20 h");
      expect(dueLabel(at(0, 1)), 'Hier à 20 h');
      expect(shortDueLabel(at(0, 1)), 'Hier à 20 h');
    });

    test('calls for attention only once it can be given', () {
      expect(at(0, 1).status, ReminderUrgency.overdue);
      expect(at(0, 9).status, ReminderUrgency.today);
      final evening = at(0, 9, given: {(day: inDays(0), number: 0)});
      expect((evening.isReady, evening.status), (false, ReminderUrgency.later));
      expect(petStatus([evening])?.label, 'À jour');
      expect(petStatus([at(0, 9)])?.label, 'À prévoir');
    });

    test('is no more once the treatment is over', () {
      expect(DueItem.nextDose(course, petName: 'Rex', now: inDays(7)), isNull);
    });
  });
}
