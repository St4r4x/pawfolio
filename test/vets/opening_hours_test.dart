import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/vets/opening_hours.dart';

/// Without the no-break spaces.
List<String>? _lines(String? hours) =>
    openingHoursLines(hours)?.map((line) => line.replaceAll('\u00a0', ' ')).toList();

String? _opening(String? hours, DateTime now) =>
    openingAt(hours, now)?.label.replaceAll('\u00a0', ' ');

void main() {
  test('writes the usual hours the way people do', () {
    expect(_lines('Mo-Fr 08:30-12:00,14:00-19:00; Sa 9:00-12:00; Su,PH off'), [
      'Lun. au ven. : 8 h 30 – 12 h, 14 h – 19 h',
      'Sam. : 9 h – 12 h',
      'Dim., jours fériés : fermé',
    ]);
    expect(_lines('Mo,Tu, Th-Sa 09:00 - 18:00;'), ['Lun., mar., jeu. au sam. : 9 h – 18 h']);
    expect(_lines('08:00-20:00'), ['Tous les jours : 8 h – 20 h']);
    expect(_lines('24/7'), ['Ouvert jour et nuit']);
  });

  test('says nothing rather than something wrong', () {
    for (final hours in [
      null,
      '',
      'Mo-Fr 08:30-12:00; SH off',
      'Mo-Fr 09:00-18:00 "sur rendez-vous"',
      'Mo[1] 09:00-12:00',
      'Dec 24-Jan 2 off',
      'Mo-Fr 09:00+',
      'sunrise-sunset',
    ]) {
      expect(_lines(hours), isNull, reason: hours);
    }
  });

  group('says whether it is open now', () {
    const usual = 'Mo-Fr 08:30-12:00,14:00-19:00; Sa 9:00-12:00';
    // The 15th is a Tuesday.
    DateTime december(int day, int hour, [int minute = 0]) => DateTime(2026, 12, day, hour, minute);

    test('and until when, or when it opens', () {
      for (final (now, expected) in [
        (december(15, 8, 30), "Ouvert maintenant, jusqu'à 12 h"),
        (december(15, 12), 'Fermé, ouvre à 14 h'),
        (december(15, 18, 59), "Ouvert maintenant, jusqu'à 19 h"),
        (december(15, 19), 'Fermé, ouvre demain à 8 h 30'),
        (december(19, 12, 5), 'Fermé, ouvre lundi à 8 h 30'),
        (december(20, 10), 'Fermé, ouvre demain à 8 h 30'),
      ]) {
        expect(_opening(usual, now), expected, reason: '$now');
      }
      expect(openingAt(usual, december(15, 9))!.isOpen, isTrue);
      expect(openingAt(usual, december(15, 13))!.isOpen, isFalse);
    });

    test('at night too', () {
      const nights = 'Fr-Su 20:00-08:00';
      expect(_opening(nights, december(18, 23)), "Ouvert maintenant, jusqu'à 8 h");
      expect(_opening(nights, december(21, 7)), "Ouvert maintenant, jusqu'à 8 h");
      expect(_opening(nights, december(14, 9)), 'Fermé, ouvre vendredi à 20 h');
      expect(_opening(nights, december(26, 7)), isNull);
      expect(_opening('08:00-24:00', december(15, 9)), "Ouvert maintenant, jusqu'à minuit");
      expect(_opening('24/7', december(25, 3)), 'Ouvert maintenant');
    });

    test('unless it is a public holiday they do not speak of', () {
      expect(_opening(usual, december(25, 10)), isNull);
      expect(_opening('$usual; PH off', december(25, 10)), 'Fermé, ouvre demain à 9 h');
      expect(_opening('$usual; PH 10:00-11:00', december(25, 9)), 'Fermé, ouvre à 10 h');
      expect(_opening(usual, december(26, 10)), "Ouvert maintenant, jusqu'à 12 h");
      // Nobody knows whether it opens on Christmas Day, nor what comes before Saturday then.
      expect(_opening(usual, december(24, 20)), 'Fermé');
    });

    test('and nothing when the hours can not be trusted', () {
      for (final hours in [null, '', 'Mo-Fr 09:00+', 'Mo-Fr 08:00-12:00; Mo-Fr 14:00-18:00']) {
        expect(openingAt(hours, december(15, 10)), isNull, reason: hours);
      }
      // One day of its own is fine.
      expect(
        _opening('Mo-Fr 08:00-18:00; Tu off', december(15, 10)),
        'Fermé, ouvre demain à 8 h',
      );
    });
  });

  test('knows the public holidays that move with Easter', () {
    for (final holiday in [
      DateTime(2026, 4, 6),
      DateTime(2026, 5, 14),
      DateTime(2026, 5, 25),
      DateTime(2027, 3, 29),
      DateTime(2027, 5, 6),
      DateTime(2027, 5, 17),
      DateTime(2027, 7, 14),
    ]) {
      expect(isPublicHoliday(holiday), isTrue, reason: '$holiday');
    }
    // Good Friday and Easter itself, which is a Sunday like any other.
    for (final day in [DateTime(2026, 4, 3), DateTime(2026, 4, 5), DateTime(2026, 12, 24)]) {
      expect(isPublicHoliday(day), isFalse, reason: '$day');
    }
  });
}
