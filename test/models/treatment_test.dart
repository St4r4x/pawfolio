import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/treatment.dart';

void main() {
  test('Treatment.fromJson parses a full record', () {
    final treatment = Treatment.fromJson({
      'id': 't1',
      'pet_id': 'p1',
      'type': 'dewormer',
      'name': 'Milbemax',
      'date_given': '2024-02-01',
      'next_due_date': '2024-05-01',
      'notes': null,
    });
    expect(treatment.type, 'dewormer');
    expect(treatment.name, 'Milbemax');
    expect(treatment.dateGiven, DateTime(2024, 2, 1));
    expect(treatment.nextDueDate, DateTime(2024, 5, 1));
  });

  test('toInsertJson sends a null reminder and null notes, so that removing them persists', () {
    final treatment = Treatment(
      id: '',
      petId: 'p1',
      type: 'antiparasitic',
      name: 'Frontline',
      dateGiven: DateTime(2024, 2, 1),
    );
    final json = treatment.toInsertJson();
    expect(json.containsKey('next_due_date'), isTrue);
    expect(json['next_due_date'], isNull);
    expect(json, containsPair('notes', null));
  });

  test('toInsertJson always sends reference, even null, so clearing it on update persists', () {
    final treatment = Treatment(
      id: '',
      petId: 'p1',
      type: 'antiparasitic',
      name: 'Frontline',
      dateGiven: DateTime(2024, 2, 1),
    );
    final json = treatment.toInsertJson();
    expect(json.containsKey('reference'), isTrue);
    expect(json['reference'], isNull);
  });

  test('Treatment.fromJson parses a barcode reference', () {
    final treatment = Treatment.fromJson({
      'id': 't1',
      'pet_id': 'p1',
      'type': 'dewormer',
      'name': 'Milbemax',
      'date_given': '2024-02-01',
      'next_due_date': null,
      'notes': null,
      'reference': '3401579999999',
    });
    expect(treatment.reference, '3401579999999');
  });

  test('toInsertJson includes a set reference', () {
    final treatment = Treatment(
      id: '',
      petId: 'p1',
      type: 'antiparasitic',
      name: 'Frontline',
      dateGiven: DateTime(2024, 2, 1),
      reference: '3401579999999',
    );
    final json = treatment.toInsertJson();
    expect(json['reference'], '3401579999999');
  });

  test('a treatment over several days keeps its times, its last day and its doses', () {
    final json = {
      'id': 't1',
      'pet_id': 'p1',
      'type': 'other',
      'name': 'Amoxicilline',
      'date_given': '2026-12-24',
      'dose_times': ['08:00:00', '20:30:00'],
      'last_day': '2026-12-30',
      'treatment_doses': [
        {
          'day': '2026-12-24',
          'number': 1,
          'given_by': 'u2',
          'given_at': '2026-12-24T19:12:00+00:00',
        },
        // From before the app kept who did it.
        {'day': '2026-12-25', 'number': 0, 'given_by': null, 'given_at': null},
      ],
    };
    final treatment = Treatment.fromJson(json);
    expect(treatment.doseTimes, const [
      TimeOfDay(hour: 8, minute: 0),
      TimeOfDay(hour: 20, minute: 30),
    ]);
    expect(treatment.lastDay, DateTime(2026, 12, 30));
    expect(treatment.given, {
      (day: DateTime(2026, 12, 24), number: 1): (
        by: 'u2',
        at: DateTime.utc(2026, 12, 24, 19, 12).toLocal(),
        sitter: null,
      ),
      (day: DateTime(2026, 12, 25), number: 0): (by: null, at: null, sitter: null),
    });

    final sent = treatment.toInsertJson();
    expect(sent['dose_times'], ['08:00', '20:30']);
    expect(sent['last_day'], '2026-12-30');
    // Kept in a table of their own.
    expect(sent, isNot(contains('treatment_doses')));
  });

  test('how much to give is sent even when it was cleared', () {
    final json = {
      'id': 't1',
      'pet_id': 'p1',
      'type': 'antibiotic',
      'name': 'Amoxicilline',
      'date_given': '2026-12-24',
    };
    expect(Treatment.fromJson({...json, 'amount': '1 comprimé'}).toInsertJson()['amount'], '1 comprimé');
    expect(Treatment.fromJson(json).toInsertJson(), containsPair('amount', null));
  });

  test('a treatment given once says so, for one that used to last', () {
    final sent = Treatment(
      id: 't1',
      petId: 'p1',
      type: 'other',
      name: 'Amoxicilline',
      dateGiven: DateTime(2026, 12, 24),
    ).toInsertJson();
    expect(sent, containsPair('dose_times', null));
    expect(sent, containsPair('last_day', null));
  });
}
