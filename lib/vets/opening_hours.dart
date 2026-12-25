import 'package:flutter/material.dart' show TimeOfDay;

import '../formatting.dart';

const _days = {
  'Mo': 'lun.',
  'Tu': 'mar.',
  'We': 'mer.',
  'Th': 'jeu.',
  'Fr': 'ven.',
  'Sa': 'sam.',
  'Su': 'dim.',
  'PH': 'jours fériés',
};

final _rule = RegExp(
  r'^(?:((?:Mo|Tu|We|Th|Fr|Sa|Su|PH)(?:[-,] ?(?:Mo|Tu|We|Th|Fr|Sa|Su|PH))*) )?'
  r'(off|closed|\d\d?:\d\d ?- ?\d\d?:\d\d(?:, ?\d\d?:\d\d ?- ?\d\d?:\d\d)*)$',
);

/// OpenStreetMap's opening hours, "Mo-Fr 08:30-12:00,14:00-19:00; Su off", as people
/// write them: one line for each group of days. Null for anything less usual, such as
/// school holidays: better no hours than wrong ones.
List<String>? openingHoursLines(String? hours) {
  if (hours == null) return null;
  if (hours.trim() == '24/7') return const ['Ouvert jour et nuit'];
  final lines = <String>[];
  for (final rule in hours.split(';').map((rule) => rule.trim()).where((rule) => rule.isNotEmpty)) {
    final match = _rule.firstMatch(rule);
    if (match == null) return null;
    final days = match[1]
        ?.replaceAll(RegExp(r', ?'), ', ')
        .replaceAll(RegExp(r'- ?'), ' au ')
        .replaceAllMapped(RegExp('Mo|Tu|We|Th|Fr|Sa|Su|PH'), (day) => _days[day[0]]!);
    final times = match[2]!.startsWith(RegExp('off|closed'))
        ? 'fermé'
        : match[2]!.split(',').map((range) => range.split('-').map(_time).join(' – ')).join(', ');
    lines.add('${capitalized(days ?? 'tous les jours')} : $times');
  }
  return lines.isEmpty ? null : lines;
}

/// "8 h 30". No line may break inside.
String _time(String text) {
  final [hour, minute] = [for (final part in text.trim().split(':')) int.parse(part)];
  return timeLabel(TimeOfDay(hour: hour, minute: minute)).replaceAll(' ', '\u00a0');
}

/// Whether a clinic is open at some point, and what to say about it: "Ouvert maintenant,
/// jusqu'à 19 h", or "Fermé, ouvre lundi à 8 h 30".
typedef Opening = ({bool isOpen, String label});

/// What [hours] say of [now], or null when they don't: they are unusual, or it is a public
/// holiday they don't speak of.
Opening? openingAt(String? hours, DateTime now) {
  if (hours == null) return null;
  if (hours.trim() == '24/7') return (isOpen: true, label: 'Ouvert maintenant');
  final rules = _rules(hours);
  if (rules == null) return null;

  final today = _spansOn(rules, now);
  final yesterday = _spansOn(rules, DateTime(now.year, now.month, now.day - 1));
  // Yesterday only matters to those open at night.
  final byNight = rules.any((rule) => rule.spans.any((span) => span.$2 > _day));
  if (today == null || yesterday == null && byNight) return null;
  final minute = now.hour * 60 + now.minute;
  for (final (start, end) in [
    // Open all night, it closes this morning.
    for (final (start, end) in yesterday ?? const <(int, int)>[]) (start - _day, end - _day),
    ...today,
  ]) {
    if (start <= minute && minute < end) {
      return (isOpen: true, label: "Ouvert maintenant, jusqu'à ${_minuteLabel(end)}");
    }
  }
  for (var days = 0; days <= 7; days++) {
    final day = DateTime(now.year, now.month, now.day + days);
    final spans = _spansOn(rules, day);
    // Whether it opens before is not known.
    if (spans == null) break;
    final starts = [
      for (final (start, _) in spans)
        if (days > 0 || start > minute) start,
    ]..sort();
    if (starts.isEmpty) continue;
    final when = switch (days) {
      0 => 'ouvre',
      1 => 'ouvre demain',
      _ => 'ouvre ${weekdayDate(day).split(' ').first}',
    };
    return (isOpen: false, label: 'Fermé, $when à ${_minuteLabel(starts.first)}');
  }
  return (isOpen: false, label: 'Fermé');
}

const _day = 24 * 60;

String _minuteLabel(int minute) => minute % _day == 0
    ? 'minuit'
    : _time('${minute % _day ~/ 60}:${minute % 60}');

const _weekdays = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];

/// The days a rule is for, or null for all of them, and when it is open on these days: from
/// one minute to another, counted from midnight. Past the next midnight, it is open at night.
typedef _Rule = ({Set<String>? days, List<(int, int)> spans});

/// Null for anything unusual.
List<_Rule>? _rules(String hours) {
  final rules = <_Rule>[];
  for (final rule in hours.split(';').map((rule) => rule.trim()).where((rule) => rule.isNotEmpty)) {
    final match = _rule.firstMatch(rule);
    if (match == null) return null;
    rules.add((
      days: match[1] == null ? null : _daysIn(match[1]!),
      spans: [
        if (!match[2]!.startsWith(RegExp('off|closed')))
          for (final range in match[2]!.split(','))
            switch ([for (final time in range.split('-')) _minuteOf(time)]) {
              [final start, final end] => (start, end > start ? end : end + _day),
              _ => throw StateError('Not a range: $range'),
            },
      ],
    ));
  }
  return rules.isEmpty ? null : rules;
}

/// "Mo,We-Fr"
Set<String> _daysIn(String text) {
  final days = <String>{};
  for (final part in text.split(',').map((part) => part.trim())) {
    final ends = [for (final day in part.split('-')) day.trim()];
    final [from, to] = [_weekdays.indexOf(ends.first), _weekdays.indexOf(ends.last)];
    if (from < 0 || to < 0) {
      days.addAll(ends);
      continue;
    }
    for (var i = from; ; i = (i + 1) % 7) {
      days.add(_weekdays[i]);
      if (i == to) break;
    }
  }
  return days;
}

int _minuteOf(String time) {
  final [hour, minute] = [for (final part in time.trim().split(':')) int.parse(part)];
  return hour * 60 + minute;
}

/// When it is open on [day], maybe never. Null when that is not known.
List<(int, int)>? _spansOn(List<_Rule> rules, DateTime day) {
  final name = isPublicHoliday(day) ? 'PH' : _weekdays[day.weekday - 1];
  final own = rules.where((rule) => rule.days?.contains(name) ?? name != 'PH').toList();
  if (own.isEmpty) return name == 'PH' ? null : const [];
  // The last one replaces the others, but those who write two for the same day often mean
  // both.
  if (own.where((rule) => rule.spans.isNotEmpty).length > 1 && own.last.spans.isNotEmpty) {
    return null;
  }
  return own.last.spans;
}

/// Whether most of France is closed on [day].
bool isPublicHoliday(DateTime day) {
  const fixed = {(1, 1), (5, 1), (5, 8), (7, 14), (8, 15), (11, 1), (11, 11), (12, 25)};
  if (fixed.contains((day.month, day.day))) return true;
  final easter = _easter(day.year);
  // Its Monday, Ascension Day and Whit Monday.
  return [1, 39, 50].any((days) {
    final holiday = DateTime(easter.year, easter.month, easter.day + days);
    return holiday.month == day.month && holiday.day == day.day;
  });
}

/// The Gregorian calendar's rule, as Meeus writes it.
DateTime _easter(int year) {
  final a = year % 19;
  final b = year ~/ 100;
  final c = year % 100;
  final d = (19 * a + b - b ~/ 4 - (b - (b + 8) ~/ 25 + 1) ~/ 3 + 15) % 30;
  final e = (32 + 2 * (b % 4) + 2 * (c ~/ 4) - d - c % 4) % 7;
  final f = d + e - 7 * ((a + 11 * d + 22 * e) ~/ 451) + 114;
  return DateTime(year, f ~/ 31, f % 31 + 1);
}
