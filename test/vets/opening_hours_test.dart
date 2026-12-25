import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/vets/opening_hours.dart';

/// Without the no-break spaces.
List<String>? _lines(String? hours) =>
    openingHoursLines(hours)?.map((line) => line.replaceAll('\u00a0', ' ')).toList();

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
}
