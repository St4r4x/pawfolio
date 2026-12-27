import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/lost_pet.dart';
import 'package:pawfolio/models/pet.dart';

void main() {
  test('finds the phone number in what was written for the sitter', () {
    for (final (text, phone) in [
      ('Camille, 06 12 34 56 78, ou Alix 07 00 00 00 00', '06 12 34 56 78'),
      ('0612345678', '0612345678'),
      ('+33 6 12 34 56 78 (Alix)', '+33 6 12 34 56 78'),
      ('06.12.34.56.78', '06.12.34.56.78'),
      ('La voisine du 12', null),
      ('Code 1206123456789', null),
      (null, null),
    ]) {
      expect(phoneIn(text), phone, reason: text);
    }
  });

  test('the poster says how a vet can tell whose it is, without the number', () {
    String? identified({String? microchip, String? tattoo, String? sex}) => LostNotice(
      pet: Pet(
        id: 'p1',
        ownerId: 'u1',
        name: 'Rex',
        species: 'dog',
        sex: sex,
        microchip: microchip,
        tattoo: tattoo,
      ),
      since: DateTime(2026, 12, 24),
      phone: '',
    ).identification;
    expect(identified(), isNull);
    expect(identified(tattoo: '2ABC123', sex: 'female'), 'Identifiée par un tatouage');
    expect(
      identified(microchip: '250269812345678', tattoo: '2ABC123'),
      "Identifié par une puce, qu'un vétérinaire peut lire",
    );
  });

  test('the poster speaks of the pet, never of its microchip number', () {
    final notice = LostNotice(
      pet: Pet(
        id: 'mia',
        ownerId: 'u1',
        name: 'Mia',
        species: 'cat',
        sex: 'female',
        birthDate: DateTime(2020, 3),
        microchip: '250269812345678',
      ),
      since: DateTime(2026, 12, 24),
      phone: '0612345678',
      place: 'rue des Lilas, Lyon',
    );
    expect(notice.headline, 'PERDUE');
    expect(notice.description(now: DateTime(2026, 12, 25)), 'Chat, femelle, 6\u00a0ans');
    expect(notice.lastSeen, 'Perdue le jeudi 24 décembre\nrue des Lilas, Lyon');
    expect(notice.question, "Vous l'avez vue ? Appelez le");
    expect(lostLabel(notice.pet), 'Mia est perdue');
    // Nobody said whether it is a male.
    const unknown = Pet(id: 'p', ownerId: 'u1', name: 'Pip', species: 'bird');
    expect(
      LostNotice(pet: unknown, since: DateTime(2026, 12, 24), phone: '').description(),
      'Oiseau',
    );
  });
}
