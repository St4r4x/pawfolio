import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/reminders.dart';

void main() {
  final now = DateTime(2024, 6, 15);

  test('keeps overdue vaccinations and treatments, listed first', () {
    final items = [
      DueItem(petId: 'p1', petName: 'Rex', label: 'Vermifuge', dueDate: DateTime(2024, 6, 15)),
      DueItem(petId: 'p1', petName: 'Rex', label: 'Rage', dueDate: DateTime(2024, 6, 14)),
    ];
    final result = sortUpcoming(items, now: now);
    expect(result.map((item) => item.label), ['Rage', 'Vermifuge']);
  });

  test('leaves out past appointments but keeps today\'s, whatever the time of day', () {
    final items = [
      DueItem(petId: 'p1', petName: 'Rex', label: 'Hier', dueDate: DateTime(2024, 6, 14), isAppointment: true),
      DueItem(petId: 'p1', petName: 'Rex', label: 'Ce matin', dueDate: DateTime(2024, 6, 15), isAppointment: true),
    ];
    final result = sortUpcoming(items, now: DateTime(2024, 6, 15, 23));
    expect(result.map((item) => item.label), ['Ce matin']);
  });

  test('sorts remaining items by due date ascending', () {
    final items = [
      DueItem(petId: 'p1', petName: 'Rex', label: 'B', dueDate: DateTime(2024, 7, 1)),
      DueItem(petId: 'p1', petName: 'Rex', label: 'A', dueDate: DateTime(2024, 6, 20)),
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

  test('dueDateLabel counts days while they are close, then gives the date', () {
    String label(int year, int month, int day) => dueDateLabel(DateTime(year, month, day), now: now);

    expect(label(2024, 5, 11), '35 jours de retard');
    expect(label(2024, 6, 14), '1 jour de retard');
    expect(label(2024, 6, 15), "Aujourd'hui");
    expect(label(2024, 6, 16), 'Demain');
    expect(label(2024, 6, 19), 'Dans 4 jours');
    expect(label(2024, 7, 15), 'Dans 30 jours');
    expect(label(2024, 7, 16), '16 juil. 2024');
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
}
