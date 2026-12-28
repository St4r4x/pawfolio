import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/pet_year.dart';
import 'package:pawfolio/providers/pet_records_provider.dart';
import 'package:pawfolio/reminders.dart';

final _now = DateTime(2026, 12, 24, 15);

final _rex = Pet(
  id: 'p1',
  ownerId: 'u1',
  name: 'Rex',
  species: 'dog',
  breed: 'Berger Allemand',
  birthDate: DateTime(2021, 9, 14),
);

/// The latest weighing first, as they come.
PetRecords _records({
  List<(DateTime, double)> weights = const [],
  List<DateTime> visits = const [],
  List<DateTime> vaccines = const [],
  List<DateTime?> documents = const [],
}) => (
  vaccinations: [
    for (final day in vaccines)
      Vaccination(id: '$day', petId: 'p1', name: 'Rage', dateAdministered: day),
  ],
  treatments: const [],
  vetVisits: [
    for (final day in visits) VetVisit(id: '$day', petId: 'p1', visitDate: day, reason: 'Contrôle'),
  ],
  weights: [
    for (final (day, weight) in weights)
      WeightEntry(id: '$day', petId: 'p1', recordedAt: day, weightKg: weight),
  ],
  journal: const [],
  expenses: const [],
  heats: const [],
  ration: null,
  routines: const [],
  documents: [
    for (final (index, day) in documents.indexed)
      PetDocument(
        id: '$index',
        petId: 'p1',
        name: 'Photo',
        path: '$index.jpg',
        mimeType: 'image/jpeg',
        createdAt: _now,
        takenOn: day,
      ),
  ],
  reminders: const <DueItem>[],
);

PetYear _year(PetRecords records, {int year = 2026, Pet? pet, DateTime? now}) =>
    PetYear.of(pet ?? _rex, records, year, now: now ?? _now);

void main() {
  test('tells what happened during the year, and only then', () {
    final year = _year(
      _records(
        weights: [
          (DateTime(2026, 12, 3), 32.4),
          (DateTime(2026, 3, 2), 31.2),
          (DateTime(2025, 11, 2), 31),
        ],
        visits: [DateTime(2027, 1, 12), DateTime(2026, 12, 28), DateTime(2026, 5, 4), DateTime(2025, 5, 4)],
        vaccines: [DateTime(2026, 2, 3), DateTime(2025, 2, 3)],
        documents: [DateTime(2026, 7, 1), DateTime(2026, 8, 1), DateTime(2025, 8, 1), null],
      ),
    );

    expect(year.title, 'Rex en 2026');
    expect(year.description, 'Berger Allemand · 5\u00A0ans');
    expect(year.photos.map((photo) => photo.takenOn!.month), [8, 7]);
    expect(year.facts, [
      ('32,4 kg', "+1,4 kg dans l'année"),
      ('1', 'rendez-vous'),
      ('1', 'vaccin'),
      ('2', 'photos'),
    ]);
  });

  group('its weight', () {
    (String, String)? weight(List<(DateTime, double)> weights, {Pet? pet}) =>
        _year(_records(weights: weights), pet: pet).facts.firstOrNull;

    test('counts from the first weighing of the year when there was none before', () {
      expect(
        weight([(DateTime(2026, 12, 3), 30), (DateTime(2026, 3, 2), 31.2)]),
        ('30 kg', "−1,2 kg dans l'année"),
      );
    });

    test('is said alone when there is nothing to compare it to', () {
      expect(weight([(DateTime(2026, 12, 3), 30)]), ('30 kg', 'sur la balance'));
      expect(weight([(DateTime(2025, 12, 3), 30)]), isNull);
      expect(weight([]), isNull);
    });

    test('is stable when it changed by less than a meal', () {
      expect(
        weight([(DateTime(2026, 12, 3), 30.2), (DateTime(2026, 3, 2), 30)]),
        ('30,2 kg', "stable dans l'année"),
      );
    });

    test('is in grams for a small one', () {
      const pepito = Pet(id: 'p1', ownerId: 'u1', name: 'Pépito', species: 'bird');
      expect(
        weight([(DateTime(2026, 12, 3), 0.036), (DateTime(2026, 3, 2), 0.032)], pet: pepito),
        ('36 g', "+4 g dans l'année"),
      );
    });
  });

  test('gives its age at the end of the year, or of its life', () {
    String? age(int year, {Pet? pet}) => _year(_records(), year: year, pet: pet).age;

    expect(age(2026), '5\u00A0ans');
    expect(age(2022), '1\u00A0an');
    expect(age(2020), isNull);
    expect(
      age(
        2026,
        pet: Pet(
          id: 'p1',
          ownerId: 'u1',
          name: 'Rex',
          species: 'dog',
          birthDate: DateTime(2021, 9, 14),
          diedOn: DateTime(2026, 6, 1),
        ),
      ),
      '4\u00A0ans',
    );
    expect(age(2026, pet: const Pet(id: 'p1', ownerId: 'u1', name: 'Mia', species: 'cat')), isNull);
  });

  test('starts with the last year there is something to tell about', () {
    final records = _records(
      weights: [(DateTime(2023, 1, 1), 20)],
      visits: [DateTime(2027, 1, 12), DateTime(2025, 5, 4)],
      documents: [DateTime(2026, 7, 1), null],
    );
    final years = yearsToTell(records, now: _now);

    expect(years, [2026, 2025, 2023]);
    expect(yearToTell(years, now: _now), 2026);
    expect(yearsToTell(_records(), now: _now), isEmpty);
  });

  test('in January, starts with the year that just ended', () {
    expect(yearToTell([2027, 2026], now: DateTime(2027, 1, 10)), 2026);
    expect(yearToTell([2027, 2026], now: DateTime(2027, 2, 1)), 2027);
    expect(yearToTell([2027, 2025], now: DateTime(2027, 1, 10)), 2027);
  });
}
