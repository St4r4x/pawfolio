import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/weights.dart';

void main() {
  test('Pet.fromJson parses a full record', () {
    final pet = Pet.fromJson({
      'id': 'p1',
      'owner_id': 'u1',
      'name': 'Rex',
      'species': 'dog',
      'breed': 'Labrador',
      'birth_date': '2020-05-01',
      'photo_url': 'https://example.com/rex.jpg',
    });
    expect(pet.name, 'Rex');
    expect(pet.species, 'dog');
    expect(pet.breed, 'Labrador');
    expect(pet.birthDate, DateTime(2020, 5, 1));
    expect(pet.photoUrl, 'https://example.com/rex.jpg');
  });

  test('Pet.fromJson handles null optional fields', () {
    final pet = Pet.fromJson({
      'id': 'p1',
      'owner_id': 'u1',
      'name': 'Mia',
      'species': 'cat',
      'breed': null,
      'birth_date': null,
      'photo_url': null,
    });
    expect(pet.breed, isNull);
    expect(pet.birthDate, isNull);
    expect(pet.photoUrl, isNull);
  });

  test('toInsertJson always sends breed/birth_date/photo_url, even when null', () {
    const pet = Pet(id: '', ownerId: '', name: 'Mia', species: 'cat');
    final json = pet.toInsertJson(ownerId: 'u1');
    expect(json['breed'], isNull);
    expect(json['birth_date'], isNull);
    expect(json['photo_url'], isNull);
    expect(json['name'], 'Mia');
  });

  test('toInsertJson includes photo_url when set', () {
    const pet = Pet(id: '', ownerId: '', name: 'Mia', species: 'cat', photoUrl: 'https://example.com/mia.jpg');
    final json = pet.toInsertJson(ownerId: 'u1');
    expect(json['photo_url'], 'https://example.com/mia.jpg');
  });

  test('the identity survives a round trip, and the target weight stays out of it', () {
    final row = {
      'id': 'p1',
      'owner_id': 'u1',
      'name': 'Rex',
      'species': 'dog',
      'sex': 'male',
      'neutered': false,
      'microchip': '250269812345678',
      'tattoo': '2ABC123',
      'allergies': 'Poulet',
      'conditions': 'Diabète',
      'target_weight_min': 30,
      'target_weight_max': 33.5,
    };
    final pet = Pet.fromJson(row);
    expect(pet.targetWeight, (min: 30.0, max: 33.5));

    final sent = pet.toInsertJson(ownerId: 'u1');
    for (final key in ['sex', 'neutered', 'microchip', 'tattoo', 'allergies', 'conditions']) {
      expect(sent[key], row[key], reason: key);
    }
    // Sent as null, it would be erased each time the pet is edited.
    expect(sent.keys, isNot(contains('target_weight_min')));
  });

  test('what is changed on its own is read, but stays out of the form', () {
    final pet = Pet.fromJson({
      'id': 'p1',
      'owner_id': 'u1',
      'name': 'Rex',
      'species': 'dog',
      'birth_date': '2014-06-01',
      'birth_date_approximate': true,
      'died_on': '2026-12-03',
      'weigh_every': 'month',
      'weighing_from': '2026-12-01',
      'conditions': 'Diabète',
      'tattoo': '2ABC123',
    });
    expect(pet.birthDateApproximate, isTrue);
    expect(pet.isInMemory, isTrue);
    expect(pet.weighing, (every: WeighingRhythm.month, from: DateTime(2026, 12)));
    // The page rebuilt after changing its care must not bring it back to life.
    final changed = pet.withCare((meals: 'Croquettes', habits: null, contact: null));
    expect(changed.diedOn, pet.diedOn);
    expect(changed.weighing, pet.weighing);
    expect(changed.conditions, 'Diabète');
    expect(changed.tattoo, '2ABC123');
    expect(changed.birthDateApproximate, isTrue);

    final sent = pet.toInsertJson(ownerId: 'u1');
    expect(sent['birth_date_approximate'], isTrue);
    expect(sent.keys, isNot(contains('died_on')));
    expect(sent.keys, isNot(contains('weigh_every')));
  });

  test('a rhythm this version does not know is no reminder', () {
    final pet = Pet.fromJson({
      'id': 'p1',
      'owner_id': 'u1',
      'name': 'Rex',
      'species': 'dog',
      'weigh_every': 'year',
      'weighing_from': '2026-12-01',
    });
    expect(pet.weighing, isNull);
  });

  test('a pet is described as it is, or as it was', () {
    Pet pet({
      String species = 'rabbit',
      String? sex,
      bool approximate = false,
      DateTime? diedOn,
    }) => Pet(
      id: '',
      ownerId: '',
      name: '',
      species: species,
      sex: sex,
      birthDate: DateTime(2014, 6),
      birthDateApproximate: approximate,
      diedOn: diedOn,
    );
    final now = DateTime(2026, 12, 25);
    expect(petDescription(pet(), now: now), 'Lapin · 12\u00a0ans');
    expect(petDescription(pet(approximate: true), now: now), 'Lapin · environ 12\u00a0ans');
    expect(petDescription(pet(species: 'dragon'), now: now), 'Autre · 12\u00a0ans');
    expect(birthLabel(pet(sex: 'female')), 'Née le 1er juin 2014');
    expect(birthLabel(pet(approximate: true)), 'Naissance vers 2014');
    expect(deathLabel(pet()), isNull);

    final died = pet(sex: 'female', diedOn: DateTime(2024, 3, 8));
    expect(petDescription(died, now: now), 'Lapin · 9\u00a0ans');
    expect(deathLabel(died), 'Décédée le 8 mars 2024');
    expect(yearsLabel(died), '2014 – 2024');
  });

  test('sexLabel agrees with the sex, and says only what is known', () {
    String? label(String? sex, bool? neutered) => sexLabel(
      Pet(id: '', ownerId: '', name: '', species: 'cat', sex: sex, neutered: neutered),
    );
    expect(label('male', true), 'Mâle, stérilisé');
    expect(label('female', false), 'Femelle, non stérilisée');
    expect(label('female', null), 'Femelle');
    expect(label(null, true), 'Stérilisé');
    expect(label(null, null), isNull);
  });

  test('what identifies it is said on one line', () {
    String? label({String? microchip, String? tattoo}) => identificationLabel(
      Pet(
        id: 'p1',
        ownerId: 'u1',
        name: 'Rex',
        species: 'dog',
        microchip: microchip,
        tattoo: tattoo,
      ),
    );
    expect(label(), isNull);
    expect(label(microchip: '250269812345678'), 'Puce 250 269 812 345 678');
    expect(label(tattoo: '2ABC123'), 'Tatouage 2ABC123');
    expect(
      label(microchip: '250269812345678', tattoo: '2ABC123'),
      'Puce 250 269 812 345 678 · Tatouage 2ABC123',
    );
  });

  test('microchipLabel groups the digits by three', () {
    expect(microchipLabel('250269812345678'), '250 269 812 345 678');
    expect(microchipLabel('1234567890'), '123 456 789 0');
  });
}
