import 'package:flutter/material.dart' show TimeOfDay;

import 'formatting.dart';
import 'models/treatment.dart';

/// One of the times a treatment over several days is given.
class Dose {
  const Dose(this.day, this.number, this.time);

  final DateTime day;

  /// Which one of the day, from 0.
  final int number;
  final TimeOfDay time;

  DateTime get at => DateTime(day.year, day.month, day.day, time.hour, time.minute);

  /// Whether it is late enough to tick it.
  bool isReady({DateTime? now}) => !at.subtract(_early).isAfter(now ?? DateTime.now());
}

/// How long before its time a dose can be ticked in the reminders. Any earlier, the
/// next one would take the place of the one just ticked, right under the finger.
const _early = Duration(hours: 3);

extension Course on Treatment {
  /// Given every day for a while, as opposed to once.
  bool get isCourse => doseTimes.isNotEmpty;

  /// Whether there are doses left to give, today or later.
  bool isUnderWay({DateTime? now}) =>
      isCourse && (lastDay == null || daysUntil(lastDay!, now: now) >= 0);

  bool isGiven(Dose dose) => tickOf(dose) != null;

  /// Who ticked [dose] and when, or null when nobody did.
  DoseTick? tickOf(Dose dose) => given[(day: _date(dose.day), number: dose.number)];

  /// Every dose planned on [day], given or not.
  List<Dose> dosesOn(DateTime day) => [
    if (daysUntil(day, now: dateGiven) >= 0 &&
        (lastDay == null || daysUntil(day, now: lastDay) <= 0))
      for (final (number, time) in doseTimes.indexed) Dose(_date(day), number, time),
  ];

  /// When it is too late for [dose]: once the next one is due. Giving both would be
  /// too much.
  DateTime endOf(Dose dose) {
    final next = dose.number + 1;
    return next < doseTimes.length
        ? Dose(dose.day, next, doseTimes[next]).at
        : Dose(_date(dose.day, plus: 1), 0, doseTimes.first).at;
  }

  /// The doses still to give, the one to give now first. Without a last day, there
  /// is no end to them.
  Iterable<Dose> dosesToCome({DateTime? now}) sync* {
    if (!isCourse) return;
    final at = now ?? DateTime.now();
    // The last dose of yesterday can still be given early in the morning.
    var day = daysUntil(dateGiven, now: at) < 0 ? _date(at, plus: -1) : _date(dateGiven);
    for (;; day = _date(day, plus: 1)) {
      final doses = dosesOn(day);
      if (doses.isEmpty) return;
      for (final dose in doses) {
        if (endOf(dose).isAfter(at) && !isGiven(dose)) yield dose;
      }
    }
  }

  /// "2 fois par jour"
  String get rhythmLabel => '${doseTimes.length} fois par jour';

  /// "du 28 déc. au 3 janv. 2027", or "depuis le 2 mars 2026" while there is no last
  /// day.
  String get periodLabel => switch (lastDay) {
    null => 'depuis le ${shortDate(dateGiven)}',
    final last when daysUntil(last, now: dateGiven) == 0 => 'le ${shortDate(last)}',
    final last => 'du ${dayMonth(dateGiven)} au ${shortDate(last)}',
  };

  /// "jour 3 sur 7", or when it starts. Null while there is no last day.
  String? progressLabel({DateTime? now}) {
    final start = daysUntil(dateGiven, now: now);
    if (start > 0) return start == 1 ? 'commence demain' : 'commence le ${dayMonth(dateGiven)}';
    final last = lastDay;
    return last == null ? null : 'jour ${1 - start} sur ${daysUntil(last, now: dateGiven) + 1}';
  }

  /// "Chaque jour à 8 h et 20 h", for whoever doesn't have the app.
  String get dailyLabel => 'Chaque jour à ${timesLabel(doseTimes)}';
}

/// "noté par Alix à 8 h 12", with what to call each person by id. Someone who left the
/// household has no name any more. Null when nothing is known.
String? tickLabel(DoseTick tick, Map<String, String> names, {DateTime? now}) {
  final DoseTick(:by, :at) = tick;
  final name = names[by];
  if (name == null && at == null) return null;
  return [
    'noté',
    if (name != null) 'par $name',
    if (at != null)
      withTime(switch (daysUntil(at, now: now)) {
        0 => '',
        -1 => 'hier',
        _ => 'le ${dayMonth(at)}',
      }, TimeOfDay.fromDateTime(at)).trimLeft(),
  ].join(' ');
}

/// "8 h, 14 h et 20 h"
String timesLabel(List<TimeOfDay> times) {
  final labels = [for (final time in times) timeLabel(time)];
  if (labels.length < 2) return labels.join();
  return '${labels.sublist(0, labels.length - 1).join(', ')} et ${labels.last}';
}

DateTime _date(DateTime date, {int plus = 0}) => DateTime(date.year, date.month, date.day + plus);
