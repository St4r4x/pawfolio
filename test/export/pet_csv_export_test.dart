import 'package:csv/csv.dart';
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/export/pet_csv_export.dart';
import 'package:pawfolio/export/pet_export_data.dart';
import 'package:pawfolio/models/expense.dart';
import 'package:pawfolio/models/heat.dart';
import 'package:pawfolio/models/journal_entry.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/models/weight_entry.dart';

void main() {
  test('buildPetExportCsv combines every category into one flat table', () {
    final data = PetExportData(
      pet: const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
      vaccinations: [
        Vaccination(
          id: 'v1',
          petId: 'p1',
          name: 'Rage',
          dateAdministered: DateTime(2024, 4, 10),
          vetId: 'lilas',
        ),
      ],
      treatments: [
        Treatment(id: 't1', petId: 'p1', type: 'dewormer', name: 'Vermifuge', amount: '1 pipette', dateGiven: DateTime(2024, 5, 1)),
        Treatment(
          id: 't2',
          petId: 'p1',
          type: 'other',
          name: 'Amoxicilline',
          dateGiven: DateTime(2024, 5, 2),
          notes: 'Avec le repas',
          doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
          lastDay: DateTime(2024, 5, 8),
        ),
      ],
      weightEntries: [WeightEntry(id: 'w1', petId: 'p1', weightKg: 12.5, recordedAt: DateTime(2024, 6, 1))],
      vetVisits: [
        VetVisit(
          id: 'vv1',
          petId: 'p1',
          visitDate: DateTime(2024, 7, 1),
          time: const TimeOfDay(hour: 8, minute: 30),
          reason: 'Contrôle, annuel',
          notes: 'Tout va bien',
          vetId: 'lilas',
          price: 45.5,
          reimbursed: 30,
        ),
      ],
      journal: [
        JournalEntry(
          id: 'j1',
          petId: 'p1',
          date: DateTime(2024, 7, 3),
          time: const TimeOfDay(hour: 7, minute: 40),
          symptom: Symptom.vomiting,
          notes: 'Deux fois',
        ),
      ],
      heats: [
        Heat(id: 'h1', petId: 'p1', startedOn: DateTime(2024, 6, 3), endedOn: DateTime(2024, 6, 20)),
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
      vetNames: const {'lilas': 'Clinique des Lilas'},
    );

    final rows = Csv().decode(buildPetExportCsv(data));

    expect(rows, hasLength(9));
    expect(rows[7], ['Chaleurs', '', '2024-06-03', '', "jusqu'au 20 juin 2024"]);
    expect(rows[8], ['Dépense', 'Croquettes', '2024-07-09', '', 'Alimentation · 64,90\u00a0€']);
    expect(rows[0], equals(['catégorie', 'libellé', 'date', 'rappel', 'notes']));
    expect(rows[1], equals(['Vaccin', 'Rage', '2024-04-10', '', 'Clinique des Lilas']));
    expect(rows[2], equals(['Traitement', 'Vermifuge', '2024-05-01', '', '1 pipette']));
    expect(rows[3], [
      'Traitement',
      'Amoxicilline',
      '2024-05-02',
      '',
      "Chaque jour à 8 h et 20 h, jusqu'au 8 mai 2024 · Avec le repas",
    ]);
    expect(rows[4], equals(['Poids', '12.5 kg', '2024-06-01', '', '']));
    // A value containing a comma round-trips correctly through CSV escaping.
    expect(rows[5], [
      'RDV vétérinaire',
      'Contrôle, annuel',
      '2024-07-01 08:30',
      '',
      'Clinique des Lilas · 45,50\u00a0€, dont 30\u00a0€ remboursés · Tout va bien',
    ]);
    expect(rows[6], ['Journal', 'Vomissement', '2024-07-03 07:40', '', 'Deux fois']);
  });
}
