import 'package:flutter/material.dart' show TimeOfDay;

import 'date_only.dart';
import 'doses.dart';
import 'formatting.dart';
import 'reminders.dart';

/// What the phone announces, each with its own times.
enum NoticeKind {
  care('Vaccins, traitements et pesées', NoticeTimes(sameDay: TimeOfDay(hour: 9, minute: 0))),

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

/// How many days of doses are planned ahead, and how many doses at most: each is
/// an alarm of its own, and Android only grants 500 to an app.
const _daysAhead = 30;
const _mostDoses = 100;

/// The doses to announce among [items], the earliest first. [next] is the first one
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
            .where((dose) => dose.at.isAfter(now))
            .map((dose) => (item, dose)),
  ]..sort((a, b) => a.$2.at.compareTo(b.$2.at));
  final announced = doses.where((dose) => dose.$2.at.isBefore(limit)).take(_mostDoses).toList();
  return (announced: announced, next: doses.elementAtOrNull(announced.length)?.$2);
}

int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;
