import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/expense.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/providers/pet_records_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/spending.dart';

final _now = DateTime(2026, 12, 24, 15);

Expense _expense(DateTime date, double price, {ExpenseKind kind = ExpenseKind.food, String? label}) =>
    Expense(id: '$date', petId: 'p1', date: date, kind: kind, price: price, label: label);

PetRecords _records({
  List<Vaccination> vaccinations = const [],
  List<Treatment> treatments = const [],
  List<VetVisit> vetVisits = const [],
  List<Expense> expenses = const [],
}) => (
  vaccinations: vaccinations,
  treatments: treatments,
  vetVisits: vetVisits,
  weights: const [],
  journal: const [],
  expenses: expenses,
  heats: const [],
  ration: null,
  routines: const [],
  documents: const [],
  reminders: const <DueItem>[],
);

void main() {
  test('every price counts, wherever it was noted, the most recent first', () {
    final spending = spendingOf(
      _records(
        vaccinations: [
          Vaccination(
            id: 'v1',
            petId: 'p1',
            name: 'Rage',
            dateAdministered: DateTime(2026, 2, 3),
            price: 55,
          ),
          Vaccination(id: 'v2', petId: 'p1', name: 'CHPL', dateAdministered: DateTime(2026, 2, 3)),
        ],
        treatments: [
          Treatment(
            id: 't1',
            petId: 'p1',
            type: 'dewormer',
            name: 'Milbemax',
            dateGiven: DateTime(2026, 9, 24),
            price: 12.5,
          ),
        ],
        vetVisits: [
          VetVisit(
            id: 'r1',
            petId: 'p1',
            visitDate: DateTime(2026, 12, 24),
            time: const TimeOfDay(hour: 9, minute: 0),
            reason: 'Contrôle',
            price: 45,
          ),
        ],
        expenses: [_expense(DateTime(2026, 11, 3), 64.9, label: 'Croquettes')],
      ),
      now: _now,
    );
    expect(
      [for (final it in spending) (it.kind, it.title, it.price)],
      [
        (ExpenseKind.visit, 'Contrôle', 45),
        (ExpenseKind.food, 'Croquettes', 64.9),
        (ExpenseKind.treatment, 'Milbemax', 12.5),
        (ExpenseKind.vaccination, 'Rage', 55),
      ],
    );
  });

  test('neither what is to come nor what is free counts', () {
    expect(
      spendingOf(
        _records(
          vetVisits: [
            VetVisit(
              id: 'r1',
              petId: 'p1',
              visitDate: DateTime(2026, 12, 24),
              time: const TimeOfDay(hour: 18, minute: 0),
              reason: 'Ce soir',
              price: 45,
            ),
            VetVisit(
              id: 'r2',
              petId: 'p1',
              visitDate: DateTime(2026, 12, 1),
              reason: 'Contrôle offert',
              price: 0,
            ),
          ],
          treatments: [
            Treatment(
              id: 't1',
              petId: 'p1',
              type: 'dewormer',
              name: 'Milbemax',
              dateGiven: DateTime(2027),
              price: 12.5,
            ),
          ],
        ),
        now: _now,
      ),
      isEmpty,
    );
  });

  test('totals are right to the cent, by kind', () {
    expect(totalOf([0.1, 0.2]), 0.3);
    expect(totalOf(List.filled(10, 19.99)), 199.9);
    expect(totalOf(const []), 0);
    final spending = spendingOf(
      _records(
        expenses: [
          _expense(DateTime(2026, 12, 1), 24.5, kind: ExpenseKind.insurance),
          _expense(DateTime(2026, 11, 1), 24.5, kind: ExpenseKind.insurance),
          _expense(DateTime(2026, 10, 1), 64.9),
        ],
      ),
      now: _now,
    );
    expect(byKind(spending), [(ExpenseKind.food, 64.9), (ExpenseKind.insurance, 49)]);
  });

  test('an expense reads what it writes, and what a later version may add', () {
    final expense = _expense(DateTime(2026, 12, 18), 64.9, label: 'Croquettes 12 kg');
    final json = expense.toInsertJson();
    expect(json, {
      'id': expense.id,
      'pet_id': 'p1',
      'spent_on': '2026-12-18',
      'kind': 'food',
      'price': 64.9,
      'reimbursed': null,
      'label': 'Croquettes 12 kg',
    });
    expect(Expense.fromJson(json).toInsertJson(), json);
    // Nor is the price of a visit one: visits have their own.
    for (final kind in ['boarding', 'visit']) {
      expect(Expense.fromJson({...json, 'kind': kind, 'price': 20}).kind, ExpenseKind.other);
    }
  });
}
