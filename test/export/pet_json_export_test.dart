import 'dart:convert';

import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/export/pet_export_data.dart';
import 'package:pawfolio/export/pet_json_export.dart';
import 'package:pawfolio/models/care_routine.dart';
import 'package:pawfolio/models/expense.dart';
import 'package:pawfolio/models/heat.dart';
import 'package:pawfolio/models/journal_entry.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/ration.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/models/weight_entry.dart';

void main() {
  test('buildPetExportJson serializes every section', () {
    final data = PetExportData(
      pet: Pet(
        id: 'p1',
        ownerId: 'u1',
        name: 'Rex',
        species: 'dog',
        breed: 'Labrador',
        birthDate: DateTime(2020, 5, 1),
      ),
      vaccinations: [
        Vaccination(id: 'v1', petId: 'p1', name: 'Rage', dateAdministered: DateTime(2024, 4, 10)),
      ],
      treatments: [
        Treatment(id: 't1', petId: 'p1', type: 'dewormer', name: 'Vermifuge', amount: '1 pipette', dateGiven: DateTime(2024, 5, 1)),
      ],
      weightEntries: [WeightEntry(id: 'w1', petId: 'p1', weightKg: 12.5, recordedAt: DateTime(2024, 6, 1))],
      vetVisits: [VetVisit(id: 'vv1', petId: 'p1', visitDate: DateTime(2024, 7, 1), time: const TimeOfDay(hour: 8, minute: 30), reason: 'Contrôle annuel')],
    );

    final json = jsonDecode(buildPetExportJson(data)) as Map<String, dynamic>;

    expect(json['pet']['name'], 'Rex');
    expect(json['pet']['breed'], 'Labrador');
    expect(json['pet']['birthDate'], '2020-05-01');
    expect(json['vaccinations'], hasLength(1));
    expect(json['vaccinations'][0]['name'], 'Rage');
    expect(json['treatments'][0]['name'], 'Vermifuge');
    expect(json['treatments'][0]['amount'], '1 pipette');
    expect(json['weightEntries'][0]['weightKg'], 12.5);
    expect(json['vetVisits'][0]['reason'], 'Contrôle annuel');
    expect(json['vetVisits'][0]['visitTime'], '08:30');
  });

  test('buildPetExportJson omits null optional pet fields', () {
    final data = PetExportData(
      pet: const Pet(id: 'p1', ownerId: 'u1', name: 'Mia', species: 'cat'),
      vaccinations: const [],
      treatments: const [],
      weightEntries: const [],
      vetVisits: const [],
    );

    final json = jsonDecode(buildPetExportJson(data)) as Map<String, dynamic>;

    expect(json['pet'].containsKey('breed'), isFalse);
    expect(json['pet'].containsKey('birthDate'), isFalse);
  });

  test('the vets, the prices and the dates of a pet that died are in it', () {
    final json = jsonDecode(
      buildPetExportJson(
        PetExportData(
          pet: Pet(
            id: 'p1',
            ownerId: 'u1',
            name: 'Rex',
            species: 'dog',
            birthDate: DateTime(2014, 6),
            birthDateApproximate: true,
            diedOn: DateTime(2026, 12, 3),
          ),
          vaccinations: [
            Vaccination(
              id: 'v1',
              petId: 'p1',
              name: 'Rage',
              dateAdministered: DateTime(2024, 4, 10),
              vetId: 'lilas',
            ),
          ],
          treatments: const [],
          weightEntries: const [],
          vetVisits: [
            VetVisit(
              id: 'vv1',
              petId: 'p1',
              visitDate: DateTime(2024, 7),
              reason: 'Contrôle',
              vetId: 'gone',
              price: 45.5,
              reimbursed: 30,
            ),
          ],
          ration: const Ration(
            petId: 'p1',
            food: PetFood.dry,
            meals: 2,
            foodName: 'Medium Adult',
            dryKcal: 380,
            activity: PetActivity.normal,
            adjustment: -5,
          ),
          routines: [
            CareRoutine(
              id: 'c1',
              petId: 'p1',
              kind: CareKind.nails,
              rhythm: CareKind.nails.usual,
              dueFrom: DateTime(2024),
              doneOn: DateTime(2024, 6, 1),
            ),
          ],
          heats: [
            Heat(
              id: 'h1',
              petId: 'p1',
              startedOn: DateTime(2024, 6, 3),
              endedOn: DateTime(2024, 6, 20),
            ),
          ],
          expenses: [
            Expense(
              id: 'e1',
              petId: 'p1',
              date: DateTime(2024, 7, 9),
              kind: ExpenseKind.food,
              price: 64.9,
              label: 'Croquettes',
            ),
          ],
          journal: [
            JournalEntry(
              id: 'j1',
              petId: 'p1',
              date: DateTime(2024, 7, 3),
              symptom: Symptom.limping,
              notes: 'Patte avant',
            ),
          ],
          vetNames: const {'lilas': 'Clinique des Lilas'},
        ),
      ),
    );
    expect(json['pet']['birthDateApproximate'], isTrue);
    expect(json['pet']['diedOn'], '2026-12-03');
    expect(json['vaccinations'][0]['vet'], 'Clinique des Lilas');
    expect(json['vetVisits'][0]['price'], 45.5);
    expect(json['vetVisits'][0]['reimbursed'], 30);
    expect(json['vetVisits'][0].containsKey('vet'), isFalse);
    expect(json['pet']['ration'], {
      'food': 'dry',
      'name': 'Medium Adult',
      'dryKcalPer100g': 380,
      'activity': 'normal',
      'mealsPerDay': 2,
      'adjustmentPercent': -5,
    });
    expect(json['careRoutines'], [
      {'kind': 'nails', 'every': 1, 'unit': 'month', 'doneOn': '2024-06-01'},
    ]);
    expect(json['heats'], [
      {'startedOn': '2024-06-03', 'endedOn': '2024-06-20'},
    ]);
    expect(json['expenses'], [
      {'kind': 'food', 'date': '2024-07-09', 'label': 'Croquettes', 'price': 64.9},
    ]);
    expect(json['journal'], [
      {'kind': 'limping', 'date': '2024-07-03', 'notes': 'Patte avant'},
    ]);
  });

  test('every pet fits in one file', () {
    PetExportData data(String name) => PetExportData(
      pet: Pet(
        id: name,
        ownerId: 'u1',
        name: name,
        species: 'dog',
        targetWeight: (min: 30, max: 33),
        bodyCheck: (shape: BodyShape.ideal, on: DateTime(2026, 12, 3)),
      ),
      vaccinations: const [],
      treatments: const [],
      weightEntries: const [],
      vetVisits: const [],
    );
    final json = jsonDecode(buildAllPetsExportJson([data('Rex'), data('Mia')])) as Map;
    expect([for (final pet in json['pets'] as List) pet['pet']['name']], ['Rex', 'Mia']);
    expect(json['pets'][0]['pet']['targetWeightKg'], {'min': 30, 'max': 33});
    expect(json['pets'][0]['pet']['bodyShape'], {'shape': 'ideal', 'date': '2026-12-03'});
  });
}
