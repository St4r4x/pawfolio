import 'formatting.dart';

class DueItem {
  const DueItem({
    required this.petId,
    required this.petName,
    required this.label,
    required this.dueDate,
    this.isAppointment = false,
  });

  final String petId;
  final String petName;
  final String label;
  final DateTime dueDate;

  /// A vet visit, as opposed to a vaccination or treatment to renew: once its
  /// date has passed it is over, not late.
  final bool isAppointment;
}

/// Sorts reminders by due date, overdue ones first, leaving out past
/// appointments.
List<DueItem> sortUpcoming(List<DueItem> items, {DateTime? now}) =>
    items.where((item) => !item.isAppointment || daysUntil(item.dueDate, now: now) >= 0).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

/// Declared most pressing first: the reminders screen lists its sections in
/// this order.
enum ReminderUrgency { overdue, today, soon, later }

ReminderUrgency reminderUrgency(DateTime dueDate, {DateTime? now}) {
  final days = daysUntil(dueDate, now: now);
  if (days < 0) return ReminderUrgency.overdue;
  if (days == 0) return ReminderUrgency.today;
  if (days <= 7) return ReminderUrgency.soon;
  return ReminderUrgency.later;
}

/// The due date as shown under a reminder: "35 jours de retard", "Demain",
/// "Dans 4 jours", and the date itself once it is more than a month away.
String dueDateLabel(DateTime dueDate, {DateTime? now}) => switch (daysUntil(dueDate, now: now)) {
  -1 => '1 jour de retard',
  < 0 && final days => '${-days} jours de retard',
  0 => "Aujourd'hui",
  1 => 'Demain',
  <= 30 && final days => 'Dans $days jours',
  _ => shortDate(dueDate),
};
