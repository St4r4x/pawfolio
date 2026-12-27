import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/formatting.dart';
import 'package:pawfolio/insights.dart';
import 'package:pawfolio/models/care_routine.dart';
import 'package:pawfolio/models/expense.dart';
import 'package:pawfolio/models/heat.dart';
import 'package:pawfolio/models/journal_entry.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/pet_records_provider.dart';
import 'package:pawfolio/reminders.dart';

import 'due_item.dart';

final _now = DateTime(2026, 12, 24, 15);

void main() {
  PetRecords records({
    List<Vaccination> vaccinations = const [],
    List<Treatment> treatments = const [],
    List<VetVisit> vetVisits = const [],
    List<WeightEntry> weights = const [],
    List<JournalEntry> journal = const [],
    List<Expense> expenses = const [],
    List<Heat> heats = const [],
    List<DueItem> reminders = const [],
  }) => (
    vaccinations: vaccinations,
    treatments: treatments,
    vetVisits: vetVisits,
    weights: weights,
    journal: journal,
    expenses: expenses,
    heats: heats,
    ration: null,
    routines: const [],
    documents: const [],
    reminders: reminders,
  );

  List<String> about(Object record, PetRecords records, {Map<String, String> vets = const {}}) => [
    for (final (:label, :value) in recordInsights(record, records, vets: vets, now: _now))
      '$label : $value',
  ];

  test('days are told from now', () {
    String label(DateTime day) => fromNowLabel(day, now: _now);

    expect(label(DateTime(2026, 12, 24)), "aujourd'hui");
    expect(label(DateTime(2026, 12, 23)), 'hier');
    expect(label(DateTime(2026, 12, 25)), 'demain');
    expect(label(DateTime(2026, 12, 4)), 'il y a 20 jours');
    expect(label(DateTime(2027, 1, 5)), 'dans 12 jours');
    expect(label(DateTime(2026, 4, 20)), 'il y a 8 mois');
    expect(label(DateTime(2025, 12, 20)), 'il y a 1 an');
    expect(label(DateTime(2024, 12)), 'il y a 2 ans');
  });

  test('a vaccination is compared with the ones before it', () {
    final last = Vaccination(
      id: 'v2',
      petId: 'p1',
      name: 'Rage',
      dateAdministered: DateTime(2026, 12, 4),
      nextDueDate: DateTime(2027, 12, 4),
      notes: 'Un peu fatigué',
    );
    final first = Vaccination(
      id: 'v1',
      petId: 'p1',
      name: 'rage',
      dateAdministered: DateTime(2025, 11, 19),
      nextDueDate: DateTime(2026, 11, 19),
    );
    final other = Vaccination(
      id: 'v3',
      petId: 'p1',
      name: 'Leptospirose',
      dateAdministered: DateTime(2025, 3),
    );
    final all = records(vaccinations: [last, first, other]);

    expect(about(last, all), [
      'Quand : il y a 20 jours',
      'Prochain rappel : dans 11 mois',
      'En tout : 2 fois depuis novembre 2025',
      'Notes : Un peu fatigué',
    ]);
    // Done since: it isn't said to be late.
    expect(about(first, all), contains('Rappel prévu : il y a 35 jours'));
    expect(about(other, all), ['Quand : il y a 22 mois']);
  });

  test('a weighing says how far the pet has come', () {
    WeightEntry entry(String id, DateTime day, double kg) =>
        WeightEntry(id: id, petId: 'p1', recordedAt: day, weightKg: kg);
    final weights = [
      entry('w3', DateTime(2026, 12, 2), 32.4),
      entry('w2', DateTime(2026, 9, 2), 32.1),
      entry('w1', DateTime(2026, 1, 20), 31),
    ];
    final all = records(weights: weights);

    expect(about(weights[0], all), [
      'Quand : il y a 22 jours',
      "Depuis la fois d'avant : +0,3 kg en 3 mois",
      'Depuis la première : +1,4 kg en 10 mois',
    ]);
    // Once is enough, when both are the same.
    expect(about(weights[1], all), hasLength(2));
    expect(about(weights[2], all), hasLength(1));
  });

  test('an appointment says where it was, and what the one before was for', () {
    final visit = VetVisit(
      id: 'r2',
      petId: 'p1',
      visitDate: DateTime(2026, 9, 3),
      reason: 'Boiterie',
      vetId: 'lilas',
    );
    final before = VetVisit(
      id: 'r1',
      petId: 'p1',
      visitDate: DateTime(2025, 11, 19),
      reason: 'Visite annuelle',
    );

    expect(
      about(visit, records(vetVisits: [visit, before]), vets: {'lilas': 'Clinique des Lilas'}),
      [
        'Quand : il y a 4 mois',
        'Vétérinaire : Clinique des Lilas',
        "La fois d'avant : Visite annuelle, 19 nov. 2025",
      ],
    );
  });

  test('an expense adds up with the others of its kind that year', () {
    Expense food(String id, DateTime day, double price) =>
        Expense(id: id, petId: 'p1', date: day, kind: ExpenseKind.food, price: price);
    final last = food('e1', DateTime(2026, 12, 18), 60);

    expect(
      about(
        last,
        records(
          expenses: [
            last,
            food('e2', DateTime(2026, 11, 3), 40.5),
            food('e3', DateTime(2025, 11, 3), 1000),
          ],
        ),
      ).last,
      'Alimentation en 2026 : ${priceLabel(100.5)}',
    );
  });

  test('symptoms are counted, but not observations about anything', () {
    JournalEntry entry(String id, Symptom symptom, DateTime day) =>
        JournalEntry(id: id, petId: 'p1', date: day, symptom: symptom);
    final all = records(
      journal: [
        entry('j1', Symptom.vomiting, DateTime(2026, 12, 20)),
        entry('j2', Symptom.vomiting, DateTime(2026, 10, 2)),
        entry('j3', Symptom.other, DateTime(2026, 9, 1)),
        entry('j4', Symptom.other, DateTime(2026, 8, 1)),
      ],
    );

    expect(about(all.journal[0], all), [
      'Quand : il y a 4 jours',
      'En tout : 2 fois depuis octobre 2026',
    ]);
    expect(about(all.journal[2], all), hasLength(1));
  });

  test('a reminder says when it was last done, and that it was put off', () {
    final rabies = Vaccination(
      id: 'v1',
      petId: 'p1',
      name: 'Rage',
      dateAdministered: DateTime(2025, 12, 20),
      nextDueDate: DateTime(2026, 12, 20),
      snoozedUntil: DateTime(2026, 12, 27),
    );

    expect(
      reminderInsights(
        dueItem('Rage', DateTime(2026, 12, 27), recordId: 'v1'),
        records(vaccinations: [rabies]),
        now: _now,
      ),
      [
        (label: 'Prévu', value: 'dim. 27 déc.'),
        (label: "D'abord prévu", value: 'dim. 20 déc.'),
        (label: 'La dernière fois', value: 'il y a 1 an'),
      ],
    );
  });

  test('what is done again and again says how often, who did it last, and how to', () {
    final teeth = CareRoutine(
      id: 'c1',
      petId: 'p1',
      kind: CareKind.teeth,
      rhythm: (every: 2, unit: CareUnit.day),
      dueFrom: DateTime(2026, 12),
      doneOn: DateTime(2026, 12, 23),
      doneBy: 'u2',
    );
    const people = {'u1': 'toi', 'u2': 'Alix'};
    final advice = (label: 'Bon à savoir', value: CareKind.teeth.advice!);
    expect(
      reminderInsights(
        DueItem.routine(teeth, petName: 'Rex', now: _now),
        records(),
        people: people,
        now: _now,
      ),
      [
        (label: 'Prévu', value: 'ven. 25 déc.'),
        (label: 'Rythme', value: 'Un jour sur deux'),
        (label: 'La dernière fois', value: 'hier, par Alix'),
        advice,
      ],
    );
    // Alone, there is no one to tell apart.
    expect(recordInsights(teeth, records(), now: _now), [
      (label: 'La prochaine fois', value: 'ven. 25 déc.'),
      (label: 'La dernière fois', value: 'hier'),
      advice,
    ]);
  });

  test('a dose says where the course is, and what is left of the box', () {
    final course = Treatment(
      id: 't1',
      petId: 'p1',
      type: 'antibiotic',
      name: 'Amoxicilline',
      dateGiven: DateTime(2026, 12, 21),
      lastDay: DateTime(2026, 12, 27),
      amount: '1 comprimé',
      stock: 6,
      stockPerDose: 1,
      doseTimes: const [TimeOfDay(hour: 20, minute: 0)],
    );
    final dose = DueItem.nextDose(course, petName: 'Rex', now: _now)!;

    final labels = [
      for (final it in reminderInsights(dose, records(treatments: [course]), now: _now)) it.label,
    ];
    expect(labels, ['Prévu', 'Rythme', 'Avancement', 'Stock']);
  });

  test('a pet is summed up, without reminders once it is gone', () {
    final all = records(
      reminders: [dueItem('Rage', inDays(-4)), dueItem('Milbemax', inDays(0))],
      weights: [
        WeightEntry(id: 'w1', petId: 'p1', recordedAt: DateTime(2026, 12, 23), weightKg: 0.85),
      ],
      vetVisits: [
        // Still to come.
        VetVisit(id: 'r2', petId: 'p1', visitDate: DateTime(2027, 2), reason: 'Contrôle'),
        VetVisit(id: 'r1', petId: 'p1', visitDate: DateTime(2026, 9, 3), reason: 'Boiterie'),
      ],
    );
    const pet = Pet(id: 'p1', ownerId: 'u1', name: 'Noisette', species: 'rabbit');

    expect(petInsights(pet, all, now: _now), [
      (label: 'En retard', value: 'Rage, prévu il y a 4 jours'),
      (label: 'Dernière pesée', value: '0,85 kg, hier'),
      (label: 'Dernier rendez-vous', value: 'Boiterie, il y a 4 mois'),
    ]);
    expect(
      petInsights(
        Pet(
          id: 'p1',
          ownerId: 'u1',
          name: 'Noisette',
          species: 'rabbit',
          diedOn: DateTime(2026, 12, 23),
        ),
        all,
        now: _now,
      ).first.label,
      'Dernière pesée',
    );
  });
}
