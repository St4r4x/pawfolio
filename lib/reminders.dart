import 'package:flutter/material.dart' show TimeOfDay;

import 'doses.dart';
import 'food_bags.dart';
import 'formatting.dart';
import 'models/care_routine.dart';
import 'models/treatment.dart';
import 'models/vet_visit.dart';
import 'stock.dart';
import 'weights.dart';

/// What a reminder can be about, by its name in the database.
enum ReminderSource {
  vaccination('vaccination'),
  treatment('treatment'),
  vetVisit('vet_visit'),

  /// Worked out by the app from the last one: the record is the pet itself.
  weighing('weighing'),

  /// What is left of a treatment runs out. Worked out by the app too: the record is the
  /// treatment.
  stock('stock'),

  /// A bag of food runs out. The record is the pet it was bought for.
  food('food'),

  /// Its nails, its coat, its litter…
  routine('routine');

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
    this.stock,
    this.routine,
    this.food,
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
      stock = null,
      routine = null,
      food = null,
      isReady = true;

  /// The next time to do [routine].
  DueItem.routine(CareRoutine this.routine, {required this.petName, DateTime? now})
    : petId = routine.petId,
      label = routine.label,
      dueDate = routine.nextOn,
      source = ReminderSource.routine,
      recordId = routine.id,
      time = null,
      amount = null,
      course = null,
      dose = null,
      stock = null,
      food = null,
      // Just done, it may be due again tomorrow.
      isReady = !routine.isDoneToday(now: now);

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

  /// A treatment to buy again, by the first day there isn't enough left for. Null when that
  /// is not known, or too far to say anything.
  static DueItem? restock(Treatment course, {required String petName, DateTime? now}) {
    final missing = course.firstMissing(now: now);
    if (missing == null || daysUntil(missing.day, now: now) > _restockAhead) return null;
    return DueItem(
      petId: course.petId,
      petName: petName,
      label: '${course.name} à racheter',
      dueDate: missing.day,
      source: ReminderSource.stock,
      recordId: course.id,
      stock: course.stock,
    );
  }

  /// A bag to buy again, by the day it should be empty. Null when that is too far to say
  /// anything, or so long ago that nobody must be counting any more.
  static DueItem? bag(FoodSupply supply, {DateTime? now}) {
    final emptyOn = supply.emptyOn;
    if (emptyOn == null) return null;
    final days = daysUntil(emptyOn, now: now);
    if (days > _restockAhead || days < -_bagForgottenAfter) return null;
    return DueItem(
      petId: supply.eaters.first.pet.id,
      petName: supply.names,
      label: 'Croquettes à racheter',
      dueDate: emptyOn,
      source: ReminderSource.food,
      recordId: supply.bag.petId,
      food: supply,
    );
  }

  final String petId;

  /// Several names, for a bag they share.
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

  /// How much is left of a treatment to buy again.
  final double? stock;

  /// What it is, for whoever has to give it.
  String get title => withAmount(label, amount);

  /// A vet visit, as opposed to a vaccination or treatment to renew: once its
  /// date has passed it is over, not late.
  bool get isAppointment => source == ReminderSource.vetVisit;

  /// The treatment over several days that [dose] is part of.
  final Treatment? course;

  /// What to give next, as opposed to a vaccination or treatment to renew.
  final Dose? dose;

  /// What to do again and again, and how often.
  final CareRoutine? routine;

  /// The bag to buy again, and who eats from it.
  final FoodSupply? food;

  /// Whether it can be dealt with already. Only a dose can be too far away, and a routine
  /// is done once a day.
  final bool isReady;

  /// Whether it runs out, rather than being due.
  bool get isToBuy => source == ReminderSource.stock || source == ReminderSource.food;

  /// Whether it can wait. Not an appointment, nor a dose, nor what there soon won't be any
  /// of.
  bool get canBePostponed => !isAppointment && dose == null && !isToBuy;

  /// The days to say so on the phone. Something to buy takes time to get: a week before,
  /// then two days before.
  List<DateTime> get announcedOn => isToBuy
      ? [
          for (final days in const [7, 2])
            DateTime(dueDate.year, dueDate.month, dueDate.day - days),
        ]
      : [dueDate];

  /// A coat that wasn't brushed yesterday can be today: that isn't late as a vaccine is. Nor is
  /// a bag that lasts longer than it should.
  bool get isNeverLate => routine != null || food != null;

  ReminderUrgency get urgency => switch (reminderUrgency(dueDate)) {
    ReminderUrgency.overdue when isNeverLate => ReminderUrgency.today,
    final urgency => urgency,
  };

  /// What its color should say. An appointment is booked: however close, there
  /// is nothing left to do about it. Nor is there about this evening's dose, this
  /// morning, nor about brushing its teeth tomorrow: a pet cared for every other day
  /// would never be up to date.
  ReminderUrgency get status => switch (urgency) {
    _ when isAppointment || !isReady => ReminderUrgency.later,
    ReminderUrgency.soon when routine != null => ReminderUrgency.later,
    final urgency => urgency,
  };
}

/// How many days before it runs out what there is to buy again is worth a line, as far as
/// notifications are planned.
const _restockAhead = 30;

/// How many days after a bag should be empty the app stops asking: another one must have been
/// opened since, without a word.
const _bagForgottenAfter = 14;

/// Sorts reminders by due date, overdue ones first, leaving out past
/// appointments.
List<DueItem> sortUpcoming(List<DueItem> items, {DateTime? now}) {
  final today = now ?? DateTime.now();
  // See [DueItem.isNeverLate].
  DateTime dayOf(DueItem item) => item.isNeverLate && daysUntil(item.dueDate, now: today) < 0
      ? DateTime(today.year, today.month, today.day)
      : item.dueDate;
  return items
      .where((item) => !item.isAppointment || !isAppointmentOver(item.dueDate, item.time, now: now))
      .toList()
    ..sort((a, b) => compareDates((dayOf(a), a.time), (dayOf(b), b.time)));
}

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
String dueLabel(DueItem item, {DateTime? now}) => switch (item.source) {
  ReminderSource.stock => _leftLabel(daysUntil(item.dueDate, now: now)),
  ReminderSource.food => bagLeftLabel(daysUntil(item.dueDate, now: now)),
  _ => withTime(
    switch (daysUntil(item.dueDate, now: now)) {
      < 0 when item.routine != null => 'Prévu ${fromNowLabel(item.dueDate, now: now)}',
      -1 when item.dose != null => 'Hier',
      -1 => '1 jour de retard',
      < 0 && final days => '${-days} jours de retard',
      0 => "Aujourd'hui",
      1 => 'Demain',
      <= 30 && final days => 'Dans $days jours',
      _ => shortDate(item.dueDate),
    },
    item.time,
  ),
};

/// How long what is left will do, [days] before the first dose without any.
String _leftLabel(int days) => switch (days) {
  <= 0 => "Il n'en reste plus assez",
  1 => 'À racheter pour demain',
  _ => 'Il en reste pour $days jours',
};

/// The same, short enough for a pill: "35 j de retard", "Prévu le 12 janv.".
String shortDueLabel(DueItem item, {DateTime? now}) {
  final days = daysUntil(item.dueDate, now: now);
  if (days < 0 && item.dose == null && !item.isNeverLate) return '${-days} j de retard';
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
/// same interval. The notes, the price and what was left were about that time.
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
      stockPerDose: last.stockPerDose,
      doseTimes: last.doseTimes,
      everyDays: last.everyDays,
      weekdays: last.weekdays,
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
bool settlesInOneTap(DueItem item) =>
    item.source == ReminderSource.treatment || item.routine != null;

/// What the button that deals with [item] says, wherever it is.
String doneLabel(DueItem item) => switch (item.source) {
  ReminderSource.vetVisit => 'Modifier',
  ReminderSource.weighing => 'Peser',
  ReminderSource.stock || ReminderSource.food => 'Racheté',
  _ when item.dose != null => 'Donné',
  _ => 'Fait',
};

/// The date a reminder is postponed to: [days] after it is due, or after today
/// when that has passed.
DateTime postponedDate(DateTime dueDate, int days, {DateTime? now}) {
  final from = daysUntil(dueDate, now: now) < 0 ? now ?? DateTime.now() : dueDate;
  return DateTime(from.year, from.month, from.day + days);
}
