import 'formatting.dart';

/// The kinds of health records, by their name in the database.
enum ReminderSource {
  vaccination('vaccination'),
  treatment('treatment'),
  vetVisit('vet_visit');

  const ReminderSource(this.json);

  final String json;

  static ReminderSource? fromJson(Object? json) =>
      values.where((source) => source.json == json).firstOrNull;
}

class DueItem {
  const DueItem({
    required this.petId,
    required this.petName,
    required this.label,
    required this.dueDate,
    required this.source,
    required this.recordId,
  });

  final String petId;
  final String petName;
  final String label;
  final DateTime dueDate;
  final ReminderSource source;

  /// The vaccination, treatment or visit this reminder comes from.
  final String recordId;

  /// A vet visit, as opposed to a vaccination or treatment to renew: once its
  /// date has passed it is over, not late.
  bool get isAppointment => source == ReminderSource.vetVisit;

  ReminderUrgency get urgency => reminderUrgency(dueDate);

  /// What its color should say. An appointment is booked: however close, there
  /// is nothing left to do about it.
  ReminderUrgency get status => isAppointment ? ReminderUrgency.later : urgency;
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

/// The same, short enough for a pill: "35 j de retard", "Prévu le 12 janv.".
String shortDueLabel(DueItem item, {DateTime? now}) {
  final days = daysUntil(item.dueDate, now: now);
  if (days < 0) return '${-days} j de retard';
  if (item.isAppointment && days > 1) return 'Prévu le ${dayMonth(item.dueDate)}';
  return dueDateLabel(item.dueDate, now: now);
}

/// A pet's health in a word or two, from its own [reminders]. Null without
/// any: nothing says whether it is up to date.
({ReminderUrgency urgency, String label})? petStatus(List<DueItem> reminders) {
  if (reminders.isEmpty) return null;
  final late = reminders.where((item) => item.status == ReminderUrgency.overdue).length;
  if (late > 0) return (urgency: ReminderUrgency.overdue, label: '$late en retard');
  return reminders.any((item) => item.status != ReminderUrgency.later)
      ? (urgency: ReminderUrgency.soon, label: 'À prévoir')
      : (urgency: ReminderUrgency.later, label: 'À jour');
}

/// When to do it again after [doneOn], keeping the interval of the last time:
/// a vaccination given in November and due the next November is due one year
/// after it is given again. Null when the last due date makes no sense.
DateTime? renewedDueDate({
  required DateTime given,
  required DateTime due,
  required DateTime doneOn,
}) {
  final days = daysUntil(due, now: given);
  if (days <= 0) return null;
  for (var months = 1; days >= months * 28; months++) {
    if (daysUntil(due, now: addMonths(given, months)) == 0) return addMonths(doneOn, months);
  }
  return DateTime(doneOn.year, doneOn.month, doneOn.day + days);
}

/// The date a reminder is postponed to: [days] after it is due, or after today
/// when that has passed.
DateTime postponedDate(DateTime dueDate, int days, {DateTime? now}) {
  final from = daysUntil(dueDate, now: now) < 0 ? now ?? DateTime.now() : dueDate;
  return DateTime(from.year, from.month, from.day + days);
}
