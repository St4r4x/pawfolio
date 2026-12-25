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
