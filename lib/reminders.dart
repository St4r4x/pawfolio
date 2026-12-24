import 'package:flutter/material.dart';

import 'date_only.dart';
import 'theme.dart';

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

/// Whole calendar days from [now] to [dueDate], negative once it has passed.
/// Counted in UTC because local days last 23 or 25 hours around clock changes.
int _daysUntil(DateTime dueDate, DateTime now) => DateTime.utc(
  dueDate.year,
  dueDate.month,
  dueDate.day,
).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

/// Sorts reminders by due date, overdue ones first, leaving out past
/// appointments.
List<DueItem> sortUpcoming(List<DueItem> items, {DateTime? now}) {
  final today = now ?? DateTime.now();
  return items
      .where((item) => !item.isAppointment || _daysUntil(item.dueDate, today) >= 0)
      .toList()
    ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
}

/// Declared most pressing first: the reminders screen lists its sections in
/// this order.
enum ReminderUrgency { overdue, today, soon, later }

ReminderUrgency reminderUrgency(DateTime dueDate, {DateTime? now}) {
  final daysUntil = _daysUntil(dueDate, now ?? DateTime.now());
  if (daysUntil < 0) return ReminderUrgency.overdue;
  if (daysUntil == 0) return ReminderUrgency.today;
  if (daysUntil <= 7) return ReminderUrgency.soon;
  return ReminderUrgency.later;
}

Color urgencyColor(ReminderUrgency urgency) => switch (urgency) {
  ReminderUrgency.overdue || ReminderUrgency.today => AppColors.error,
  ReminderUrgency.soon => AppColors.warningDueSoon,
  ReminderUrgency.later => AppColors.muted,
};

/// The due date as shown under a reminder. Says "en retard" in words, since
/// overdue and due-today reminders share the same color.
String dueDateLabel(DateTime dueDate, {DateTime? now}) =>
    reminderUrgency(dueDate, now: now) == ReminderUrgency.overdue
    ? 'En retard depuis le ${dateOnly(dueDate)}'
    : dateOnly(dueDate);
