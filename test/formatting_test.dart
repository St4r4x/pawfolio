import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/formatting.dart';

void main() {
  test('a birthday comes once a year, even for one born on 29 February', () {
    final born = DateTime(2020, 2, 29);
    expect(birthdayToday(born, now: DateTime(2024, 2, 29, 23)), 4);
    expect(birthdayToday(born, now: DateTime(2025, 2, 28)), 5);
    expect(birthdayToday(born, now: DateTime(2024, 2, 28)), isNull);
    expect(birthdayToday(born, now: DateTime(2025, 3, 1)), isNull);
    // Not on the day it was born.
    expect(birthdayToday(born, now: born), isNull);
  });

  test('dates are written the French way', () {
    expect(shortDate(DateTime(2027, 4, 12)), '12 avr. 2027');
    expect(shortDate(DateTime(2027, 1, 1)), '1er janv. 2027');
    expect(dayMonth(DateTime(2026, 12, 2)), '2 déc.');
    expect(longDate(DateTime(2025, 11, 19), now: DateTime(2026, 12, 24)), '19 novembre 2025');
    expect(
      longDate(DateTime(2026, 12, 24), now: DateTime(2026, 12, 24, 23, 59)),
      "Aujourd'hui, 24 décembre",
    );
  });

  test('times are written as they are said', () {
    expect(timeLabel(const TimeOfDay(hour: 8, minute: 5)), '8 h 05');
    expect(timeLabel(const TimeOfDay(hour: 14, minute: 0)), '14 h');
    expect(withTime('Demain', const TimeOfDay(hour: 14, minute: 30)), 'Demain à 14 h 30');
    expect(withTime('Demain', null), 'Demain');
  });

  test('ages turn over on the birthday, not before', () {
    final now = DateTime(2026, 12, 24);
    expect(ageLabel(DateTime(2026, 11, 25), now: now), "moins d'un mois");
    expect(ageLabel(DateTime(2026, 11, 24), now: now), '1\u00a0mois');
    expect(ageLabel(DateTime(2025, 12, 25), now: now), '11\u00a0mois');
    expect(ageLabel(DateTime(2025, 12, 24), now: now), '1\u00a0an');
    expect(ageLabel(DateTime(2021, 3, 1), now: now), '5\u00a0ans');
    expect(
      ageLabel(DateTime(2021, 3, 1), now: now, approximate: true),
      'environ 5\u00a0ans',
    );
  });

  test('prices are written, and read back, the French way', () {
    expect(priceLabel(45), '45\u00a0€');
    expect(priceLabel(45.5), '45,50\u00a0€');
    expect(priceLabel(1250.05, unit: false), '1250,05');
    for (final (text, euros) in [('45', 45), (' 45,5 € ', 45.5), ('1 250.05', 1250.05), ('0', 0)]) {
      expect(parsePrice(text), euros, reason: text);
    }
    for (final text in ['', 'cher', '-5', '1000000', 'Infinity', 'NaN']) {
      expect(parsePrice(text), isNull, reason: text);
    }
  });

  test('what the insurance gave back is part of the price', () {
    expect(paidLabel(45, null), '45\u00a0€');
    expect(paidLabel(45, 0), '45\u00a0€');
    expect(paidLabel(45, 30.5), '45\u00a0€, dont 30,50\u00a0€ remboursés');
    expect(refundLabel(1), '1\u00a0€ remboursé');
  });

  test('addMonths stops at the end of a shorter month', () {
    expect(addMonths(DateTime(2026, 12, 24, 15, 30), 12), DateTime(2027, 12, 24));
    expect(addMonths(DateTime(2027, 1, 31), 1), DateTime(2027, 2, 28));
    expect(addMonths(DateTime(2026, 11, 30), 3), DateTime(2027, 2, 28));
    expect(addMonths(DateTime(2028, 2, 29), 12), DateTime(2029, 2, 28));
  });
}
