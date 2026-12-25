import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/data/tips.dart';

void main() {
  final year = [for (var day = 0; day < 365; day++) DateTime(2026, 12, 24 + day)];
  const owners = [
    <String>{},
    {'dog'},
    {'cat'},
    {'rabbit'},
    {'rodent'},
    {'bird'},
    {'other'},
    {'dog', 'cat', 'rabbit', 'rodent', 'bird', 'other'},
  ];

  test('every day has a tip, about the right animals and the right season', () {
    for (final species in owners) {
      for (final day in year) {
        final tip = tipOfTheDay(day, species);
        expect(tip.suits(species), isTrue);
        expect(tip.months?.contains(day.month) ?? true, isTrue, reason: '${tip.title}, $day');
      }
    }
  });

  test('the tip lasts all day, and the theme changes the next one', () {
    for (final species in owners) {
      for (final day in year) {
        final tip = tipOfTheDay(day, species);
        expect(tipOfTheDay(DateTime(day.year, day.month, day.day, 23, 59), species), tip);
        final tomorrow = tipOfTheDay(DateTime(day.year, day.month, day.day + 1), species);
        expect(tomorrow.theme, isNot(tip.theme));
      }
    }
  });

  test('over a year, each tip gets its day', () {
    for (final species in owners) {
      final shown = {for (final day in year) tipOfTheDay(day, species)};
      expect(
        [
          for (final tip in tips)
            if (tip.suits(species) && !shown.contains(tip)) tip.title,
        ],
        isEmpty,
        reason: '$species',
      );
    }
  });

  test('no page repeats the same picture on every card', () {
    for (final theme in TipTheme.values) {
      final icons = [for (final tip in tips) if (tip.theme == theme) tip.icon];
      expect(icons.toSet().length, greaterThan(icons.length ~/ 2), reason: theme.label);
    }
  });

  test('a phone set before 2026 still gets a tip', () {
    expect(tipOfTheDay(DateTime(2020, 2, 29), {'dog'}).suits({'dog'}), isTrue);
  });
}
