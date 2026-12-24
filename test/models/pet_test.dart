import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/pet.dart';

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
      'allergies': 'Poulet',
      'target_weight_min': 30,
      'target_weight_max': 33.5,
    };
    final pet = Pet.fromJson(row);
    expect(pet.targetWeight, (min: 30.0, max: 33.5));

    final sent = pet.toInsertJson(ownerId: 'u1');
    for (final key in ['sex', 'neutered', 'microchip', 'allergies']) {
      expect(sent[key], row[key], reason: key);
    }
    // Sent as null, it would be erased each time the pet is edited.
    expect(sent.keys, isNot(contains('target_weight_min')));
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

  test('microchipLabel groups the digits by three', () {
    expect(microchipLabel('250269812345678'), '250 269 812 345 678');
    expect(microchipLabel('1234567890'), '123 456 789 0');
  });
}
