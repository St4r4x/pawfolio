import 'package:flutter/material.dart' show TimeOfDay;

import 'formatting.dart';
import 'models/moment.dart';

/// How many days of meals and walks are kept, today included.
const momentDays = 7;

extension MomentsOfPet on List<Moment> {
  /// Those of one pet, still the latest first.
  List<Moment> of(String petId) => [
    for (final moment in this)
      if (moment.petId == petId) moment,
  ];

  /// The latest of that [kind], or null without any.
  Moment? latest(MomentKind kind) => where((moment) => moment.kind == kind).firstOrNull;

  /// How many of that [kind] there were today.
  int countToday(MomentKind kind, {DateTime? now}) =>
      where((moment) => moment.kind == kind && daysUntil(moment.at, now: now) == 0).length;
}

/// "à 7 h 40, par Alix", or "hier à 19 h 30". [names] is what to call each person by id:
/// someone who left the household has no name any more.
String momentLabel(Moment moment, Map<String, String> names, {DateTime? now}) {
  // In one piece: it lands at the end of a line more often than not.
  final time = timeLabel(TimeOfDay.fromDateTime(moment.at)).replaceAll(' ', '\u00a0');
  final when = switch (daysUntil(moment.at, now: now)) {
    0 => 'à $time',
    -1 => 'hier à $time',
    _ => '${weekdayNames[moment.at.weekday - 1]} à $time',
  };
  return [when, if (names[moment.by] case final name?) 'par $name'].join(', ');
}

/// Why another meal may be one too many: the last one was a short while ago, or the pet has
/// had its [meals] of the day. Null when there is nothing to say. [moments] are those of the
/// pet called [petName], the latest first.
String? mealWarning(
  List<Moment> moments,
  Map<String, String> names, {
  required String petName,
  required DateTime now,
  int? meals,
}) {
  final last = moments.latest(MomentKind.meal);
  if (last == null) return null;
  final given = moments.countToday(MomentKind.meal, now: now);
  // A kitten that eats five times a day does so every three hours.
  final soon = Duration(hours: meals != null && meals > 3 ? 1 : 3);
  if (now.difference(last.at).abs() < soon) {
    return 'Son dernier repas est noté ${momentLabel(last, names, now: now)}.';
  }
  if (meals != null && given >= meals) {
    return '$petName a déjà eu ${given == 1 ? 'son repas' : 'ses $given repas'} du jour. Le dernier '
        'est noté ${momentLabel(last, names, now: now)}.';
  }
  return null;
}
