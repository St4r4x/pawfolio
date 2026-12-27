import 'package:flutter/material.dart' show TimeOfDay;

import 'date_only.dart';
import 'doses.dart';
import 'formatting.dart';
import 'reminders.dart';

/// What the phone announces, each with its own times.
enum NoticeKind {
  care('Vaccins, traitements et soins', NoticeTimes(sameDay: TimeOfDay(hour: 9, minute: 0))),

  /// Also the evening before, while there is still time to get ready for it.
  appointment('Rendez-vous', NoticeTimes(dayBefore: _evening, sameDay: TimeOfDay(hour: 9, minute: 0)));

  const NoticeKind(this.label, this.usual);

  final String label;

  /// Until the user chooses.
  final NoticeTimes usual;
}

const _evening = TimeOfDay(hour: 18, minute: 0);

/// At what time the phone announces something, the day before and on the day.
/// Null stays silent.
class NoticeTimes {
  const NoticeTimes({this.dayBefore, this.sameDay});

  final TimeOfDay? dayBefore;
  final TimeOfDay? sameDay;

  factory NoticeTimes.fromJson(Map<String, dynamic> json) => NoticeTimes(
    dayBefore: parseTime(json['day_before'] as String?),
    sameDay: parseTime(json['same_day'] as String?),
  );

  Map<String, dynamic> toJson() => {
    'day_before': dayBefore == null ? null : timeOnly(dayBefore!),
    'same_day': sameDay == null ? null : timeOnly(sameDay!),
  };

  /// "La veille vers 18 h", then "Le jour même vers 9 h" on a second line.
  String get label => dayBefore == null && sameDay == null
      ? 'Pas de notification'
      : [
          if (dayBefore case final time?) 'La veille vers ${timeLabel(time)}',
          if (sameDay case final time?) 'Le jour même vers ${timeLabel(time)}',
        ].join('\n');

  /// When to announce something due on [date], in the phone's own time.
  ///
  /// Android can be an hour late: on the day, an appointment at [time] could have
  /// started by then. It is announced the day before instead, even if that wasn't
  /// asked for, rather than not at all.
  List<DateTime> on(DateTime date, {TimeOfDay? time}) {
    DateTime at(int daysBefore, TimeOfDay time) =>
        DateTime(date.year, date.month, date.day - daysBefore, time.hour, time.minute);
    final sameDay = this.sameDay;
    final tooLate = sameDay != null && time != null && _minutes(time) <= _minutes(sameDay) + 60;
    final dayBefore = this.dayBefore ?? (tooLate ? _evening : null);
    return [
      if (dayBefore != null) at(1, dayBefore),
      if (sameDay != null && !tooLate) at(0, sameDay),
    ];
  }

  /// When to ask once more about something that was due on [date], unless it was done
  /// since. Null when the user wants no notification.
  DateTime? againAfter(DateTime date) {
    final time = sameDay ?? dayBefore;
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day + daysLate, time.hour, time.minute);
  }

  /// How late something is when it is announced again.
  static const daysLate = 3;

  /// What the form of an appointment says about the notifications still to come:
  /// "Rappel la veille vers 18 h". Null without any.
  String? comingLabel(DateTime date, {TimeOfDay? time, DateTime? now}) {
    final coming = [
      for (final at in on(date, time: time))
        if (at.isAfter(now ?? DateTime.now()))
          '${daysUntil(date, now: at) == 1 ? 'la veille' : 'le jour même'} vers '
              '${timeLabel(TimeOfDay.fromDateTime(at))}',
    ];
    return coming.isEmpty ? null : 'Rappel ${coming.join(' et ')}';
  }
}

/// What the user wants the phone to announce.
class NoticeChoices {
  const NoticeChoices({this.times = const {}, this.repeatsDoses = true});

  /// Those that were changed.
  final Map<NoticeKind, NoticeTimes> times;

  /// Whether a dose nobody has ticked is announced once more.
  final bool repeatsDoses;

  NoticeTimes operator [](NoticeKind kind) => times[kind] ?? kind.usual;
}

/// How long after its time a dose is announced again. Its first notification has often been
/// swept away by then, with the hands full.
const doseRepeatedAfter = Duration(minutes: 30);

/// How many days of doses are planned ahead, and how many doses at most: each is
/// an alarm of its own, and Android only grants 500 to an app.
const _daysAhead = 30;
const _mostDoses = 100;

/// How many of them are announced twice. The phone plans them all over again each time the app
/// is opened: that would take too long with twice as many.
const _mostRepeated = 40;

/// The doses to announce among [items], the earliest first: those to come, and those that are
/// just late enough to be announced again. [next] is the first one
/// that had to be left out: by then, the app must have been opened again.
({List<(DueItem, Dose)> announced, Dose? next}) dosesToAnnounce(
  Iterable<DueItem> items, {
  required DateTime now,
}) {
  final limit = DateTime(now.year, now.month, now.day + _daysAhead);
  // A day more than needed, to know what comes next.
  final end = DateTime(now.year, now.month, now.day + _daysAhead + 1);
  final doses = [
    for (final item in items)
      if (item.course case final course? when item.dose != null)
        ...course
            .dosesToCome(now: now)
            .takeWhile((dose) => dose.day.isBefore(end))
            .where((dose) => dose.at.add(doseRepeatedAfter).isAfter(now))
            .map((dose) => (item, dose)),
  ]..sort((a, b) => a.$2.at.compareTo(b.$2.at));
  final announced = doses.where((dose) => dose.$2.at.isBefore(limit)).take(_mostDoses).toList();
  return (announced: announced, next: doses.elementAtOrNull(announced.length)?.$2);
}

/// A reminder to announce, and which dose for a treatment over several days.
typedef Announced = ({DueItem item, Dose? dose});

/// What the phone says about one pet at one time. [until] is when that stops being true, or
/// is said again, for the doses.
typedef Notice = ({
  DateTime at,
  DateTime? until,
  String petName,
  List<Announced> announced,
  List<String> lines,
});

/// Everything to announce about [items], as chosen in [notices]. What is due at the same time
/// for the same pet comes together, except that doses stay apart from the rest: they are the
/// only ones to go away by themselves.
List<Notice> noticesOf(
  Iterable<DueItem> items,
  NoticeChoices notices, {
  required DateTime now,
}) {
  final groups =
      <({DateTime at, String petId, String petName, bool doses, bool again}), List<Announced>>{};
  void add(DateTime at, DueItem item, {Dose? dose, bool again = false}) {
    if (at.isBefore(now)) return;
    groups
        .putIfAbsent((
          at: at,
          petId: item.petId,
          // A bag of food may be for others as well: it comes on its own.
          petName: item.petName,
          doses: dose != null,
          again: again,
        ), () => [])
        .add((item: item, dose: dose));
  }

  for (final item in items.where((item) => item.dose == null)) {
    final kind = item.isAppointment ? NoticeKind.appointment : NoticeKind.care;
    final times = notices[kind];
    for (final day in item.announcedOn) {
      for (final at in times.on(day, time: item.time)) {
        add(at, item);
      }
    }
    // An appointment is over by then. What there was to buy was announced twice already.
    if (times.againAfter(item.dueDate) case final again? when item.canBePostponed) {
      add(again, item);
    }
  }
  final repeats = <Dose, DateTime>{};
  for (final (index, (item, dose)) in dosesToAnnounce(items, now: now).announced.indexed) {
    add(dose.at, item, dose: dose);
    final again = dose.at.add(doseRepeatedAfter);
    if (!notices.repeatsDoses || index >= _mostRepeated) continue;
    // Too late for it once the next one is due.
    if (!again.isBefore(item.course!.endOf(dose))) continue;
    repeats[dose] = again;
    add(again, item, dose: dose, again: true);
  }
  return [
    for (final MapEntry(key: (:at, petId: _, :petName, doses: _, :again), value: announced)
        in groups.entries)
      (
        at: at,
        // Next to the evening's, this morning's would ask for a second tablet. The same goes
        // for a dose that is announced twice.
        until: [
          for (final (:item, :dose) in announced)
            if (dose != null) (again ? null : repeats[dose]) ?? item.course!.endOf(dose),
        ].fold(null, (first, end) => first == null || end.isBefore(first) ? end : first),
        petName: petName,
        announced: announced,
        lines: _linesOf(announced, at),
      ),
  ];
}

/// How long before announcing something the phone checks that nobody has done it. Up to
/// Android 11, a sleeping phone wakes up for an app every nine minutes at most: any later,
/// the announcement itself would be late.
const _checkedBefore = Duration(minutes: 10);

/// When to check next, for what [noticesOf] announces: in a day at the latest, as someone may
/// have added something this phone doesn't know about.
DateTime nextCheck(Iterable<Notice> notices, {required DateTime now}) => notices
    .map((notice) => notice.at.subtract(_checkedBefore))
    .where((at) => at.isAfter(now))
    .fold(
      now.add(const Duration(days: 1)),
      (first, at) => at.isBefore(first) ? at : first,
    );

/// What the phone says once there are too many doses to plan them all. The app has to be
/// opened again.
const pausedTitle = 'Un traitement est en cours';
const pausedText = 'Ouvre Pawfolio pour continuer à recevoir ses rappels.';

/// What is said [at] that time about one of the things announced together, and the day or time
/// to say it with. Null for what is to be done today.
({String? day, String text}) partOf(Announced announced, DateTime at) {
  final (:item, :dose) = announced;
  return (
    day: switch (item) {
      _ when dose != null =>
        '${at.isAfter(dose.at) ? 'Oublié ? ' : ''}À donner à ${timeLabel(dose.time)}',
      // An appointment is only useful with its day and time.
      DueItem(isAppointment: true) => dueLabel(item, now: at),
      // Nothing is due yet: how long is left is said with it.
      DueItem(isToBuy: true) => null,
      _ => daysUntil(item.dueDate, now: at) == 0 ? null : dueLabel(item, now: at),
    },
    text: item.isToBuy
        ? '${item.title}, ${uncapitalized(dueLabel(item, now: at))}'
        : item.title,
  );
}

/// One line for each day or time: "Milbemax", then "Demain à 8 h 30 : Contrôle". The function
/// take_due_push_notices, in the database, does the same.
List<String> _linesOf(List<Announced> announced, DateTime at) {
  final titles = <String?, List<String>>{};
  for (final one in announced) {
    final (:day, :text) = partOf(one, at);
    titles.putIfAbsent(day, () => []).add(text);
  }
  return [
    // To be done today, it doesn't say so. After the others, it would seem to be for
    // the same day as them.
    ?titles[null]?.join(' · '),
    for (final MapEntry(key: day, value: titles) in titles.entries)
      if (day != null) '$day : ${titles.join(' · ')}',
  ];
}

int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;
