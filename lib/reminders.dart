import 'package:flutter/material.dart' show TimeOfDay;

import 'doses.dart';
import 'formatting.dart';
import 'models/treatment.dart';
import 'models/vet_visit.dart';
import 'weights.dart';

/// What a reminder can be about, by its name in the database.
enum ReminderSource {
  vaccination('vaccination'),
  treatment('treatment'),
  vetVisit('vet_visit'),

  /// Worked out by the app from the last one: the record is the pet itself.
  weighing('weighing');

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
    this.time,
    this.amount,
    this.course,
    this.dose,
    this.isReady = true,
  });

  /// The next time to weigh a pet, whose [last] weighing may be unknown.
  DueItem.weighing(WeighingPlan plan, {required this.petId, required this.petName, DateTime? last})
    : label = 'Pesée',
      dueDate = nextWeighing(plan, last: last),
      source = ReminderSource.weighing,
      recordId = petId,
      time = null,
      amount = null,
      course = null,
      dose = null,
      isReady = true;

  /// The next dose of a treatment over several days. Null when none is left.
  static DueItem? nextDose(Treatment course, {required String petName, DateTime? now}) {
    final dose = course.dosesToCome(now: now).firstOrNull;
    if (dose == null) return null;
    return DueItem(
      petId: course.petId,
      petName: petName,
      label: course.name,
      dueDate: dose.day,
      time: dose.time,
      source: ReminderSource.treatment,
      recordId: course.id,
      amount: course.amount,
      course: course,
      dose: dose,
      isReady: dose.isReady(now: now),
    );
  }

  final String petId;
  final String petName;
  final String label;
  final DateTime dueDate;

  /// When an appointment has one, or that of a dose.
  final TimeOfDay? time;
  final ReminderSource source;

  /// The vaccination, treatment or visit this reminder comes from.
  final String recordId;

  /// How much to give, when a treatment says so.
  final String? amount;

  /// What it is, for whoever has to give it.
  String get title => withAmount(label, amount);

  /// A vet visit, as opposed to a vaccination or treatment to renew: once its
  /// date has passed it is over, not late.
  bool get isAppointment => source == ReminderSource.vetVisit;

  /// The treatment over several days that [dose] is part of.
  final Treatment? course;

  /// What to give next, as opposed to a vaccination or treatment to renew.
  final Dose? dose;

  /// Whether it can be dealt with already. Only a dose can be too far away.
  final bool isReady;

  ReminderUrgency get urgency => reminderUrgency(dueDate);

  /// What its color should say. An appointment is booked: however close, there
  /// is nothing left to do about it. Nor is there about this evening's dose, this
  /// morning.
  ReminderUrgency get status => isAppointment || !isReady ? ReminderUrgency.later : urgency;
}

/// Sorts reminders by due date, overdue ones first, leaving out past
/// appointments.
List<DueItem> sortUpcoming(List<DueItem> items, {DateTime? now}) =>
    items
        .where((item) => !item.isAppointment || !isAppointmentOver(item.dueDate, item.time, now: now))
        .toList()
      ..sort((a, b) => compareDates((a.dueDate, a.time), (b.dueDate, b.time)));

/// The earliest first. On the same day, what has a time comes last, in that order.
int compareDates((DateTime, TimeOfDay?) a, (DateTime, TimeOfDay?) b) {
  final byDate = a.$1.compareTo(b.$1);
  if (byDate != 0) return byDate;
  return switch ((a.$2, b.$2)) {
    (final a?, final b?) => a.compareTo(b),
    (final a, final b) => (a == null ? 0 : 1) - (b == null ? 0 : 1),
  };
}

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

/// When it is due, as shown under a reminder: "35 jours de retard", "Demain à
/// 8 h 30", "Dans 4 jours", and the date itself once it is more than a month away.
String dueLabel(DueItem item, {DateTime? now}) => withTime(
  switch (daysUntil(item.dueDate, now: now)) {
    -1 when item.dose != null => 'Hier',
    -1 => '1 jour de retard',
    < 0 && final days => '${-days} jours de retard',
    0 => "Aujourd'hui",
    1 => 'Demain',
    <= 30 && final days => 'Dans $days jours',
    _ => shortDate(item.dueDate),
  },
  item.time,
);

/// The same, short enough for a pill: "35 j de retard", "Prévu le 12 janv.".
String shortDueLabel(DueItem item, {DateTime? now}) {
  final days = daysUntil(item.dueDate, now: now);
  if (days < 0 && item.dose == null) return '${-days} j de retard';
  if (item.isAppointment && days > 1) return 'Prévu le ${dayMonth(item.dueDate)}';
  return dueLabel(item, now: now);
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

/// [last] given again on [doneOn]: the same thing, for as many days, and due again after the
/// same interval. The notes were about that time.
Treatment renewedTreatment(Treatment last, {required String id, required DateTime doneOn}) =>
    Treatment(
      id: id,
      petId: last.petId,
      type: last.type,
      name: last.name,
      dateGiven: doneOn,
      nextDueDate: switch (last.nextDueDate) {
        final due? => renewedDueDate(given: last.dateGiven, due: due, doneOn: doneOn),
        null => null,
      },
      reference: last.reference,
      amount: last.amount,
      doseTimes: last.doseTimes,
      lastDay: switch (last.lastDay) {
        final day? => DateTime(
          day.year,
          day.month,
          day.day + daysUntil(doneOn, now: last.dateGiven),
        ),
        null => null,
      },
    );

/// Whether "done" says all there is to say about [item]. The others have a form: a vaccine
/// has a vet and a certificate, a weighing has a weight.
bool settlesInOneTap(DueItem item) => item.source == ReminderSource.treatment;

/// The date a reminder is postponed to: [days] after it is due, or after today
/// when that has passed.
DateTime postponedDate(DateTime dueDate, int days, {DateTime? now}) {
  final from = daysUntil(dueDate, now: now) < 0 ? now ?? DateTime.now() : dueDate;
  return DateTime(from.year, from.month, from.day + days);
}
