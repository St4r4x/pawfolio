import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/browser.dart';
import 'package:pawfolio/models/sitting.dart';
import 'package:pawfolio/sittings.dart';

void main() {
  Sitting stay(DateTime from, DateTime until, {String id = 's1', List<String> pets = const ['rex']}) =>
      Sitting(id: id, secret: 'abc', sitter: 'Léa', from: from, until: until, petIds: pets);
  final holidays = stay(DateTime(2026, 12, 26), DateTime(2027, 1, 2));

  test('its link opens the web version, from the phone app as from a browser', () {
    expect('${sitterLink(holidays)}', 'https://st4r4x.github.io/pawfolio/#/garde/abc');
    expect(
      '${sitterLink(holidays, browser: Browser(address: Uri.parse('https://pawfolio.example/app/')))}',
      'https://pawfolio.example/app/#/garde/abc',
    );
  });

  test('its message says who, when, and gives the link', () {
    final message = sitterMessage(holidays, ['Rex', 'Mia'], sitterLink(holidays));
    expect(message, startsWith("Pour t'occuper de Rex et Mia, du 26 déc. au 2 janv. 2027 : "));
    expect(message.split('\n'), contains('https://st4r4x.github.io/pawfolio/#/garde/abc'));
  });

  test('says when it is', () {
    expect(holidays.statusLabel(now: DateTime(2026, 12, 25, 23)), 'Léa, dès le 26 déc.');
    expect(holidays.statusLabel(now: DateTime(2026, 12, 26)), "Léa, jusqu'au 2 janv.");
    expect(holidays.statusLabel(now: DateTime(2027, 1, 2, 20)), "Léa, jusqu'au 2 janv.");
    final day = stay(DateTime(2026, 12, 26), DateTime(2026, 12, 26));
    expect(day.daysLabel, 'le 26 déc. 2026');
  });

  test('those of a pet are the ones that are not over, the first to come first', () {
    final all = [
      stay(DateTime(2027, 2, 1), DateTime(2027, 2, 8), id: 'later'),
      stay(DateTime(2026, 12, 1), DateTime(2026, 12, 23), id: 'over'),
      stay(DateTime(2026, 12, 20), DateTime(2026, 12, 24), id: 'last day', pets: ['mia', 'rex']),
      stay(DateTime(2026, 12, 20), DateTime(2027, 1, 2), id: 'other', pets: ['mia']),
    ];
    expect(
      [for (final it in sittingsOf(all, 'rex', now: DateTime(2026, 12, 24, 22))) it.id],
      ['last day', 'later'],
    );
  });

  test('finds the phone numbers in a note, however they are written', () {
    expect(phonesIn('Camille, 06 12 34 56 78'), ['06 12 34 56 78']);
    expect(phonesIn('06.12.34.56.78 ou 0612345679'), ['06.12.34.56.78', '0612345679']);
    expect(phonesIn('Moi : +33 6 12 34 56 78\nMaman : 04-72-00-00-00'), [
      '+33 6 12 34 56 78',
      '04-72-00-00-00',
    ]);
    // A door code, a chip, a date.
    expect(phonesIn('Code 4512, puce 250269812345678, retour le 02/01/2027'), isEmpty);
    expect(phonesIn('Chez les voisins'), isEmpty);
  });
}
