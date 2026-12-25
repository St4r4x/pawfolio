import 'package:flutter/material.dart' show TimeOfDay;

import 'date_only.dart';
import 'formatting.dart';

/// What the phone announces, each with its own times.
enum NoticeKind {
  care('Vaccins et traitements', NoticeTimes(sameDay: TimeOfDay(hour: 9, minute: 0))),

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

int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;
