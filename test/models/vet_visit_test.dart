import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/vet_visit.dart';

void main() {
  test('VetVisit.fromJson parses a full record', () {
    final visit = VetVisit.fromJson({
      'id': 'vv1',
      'pet_id': 'p1',
      'visit_date': '2024-04-10',
      'visit_time': '08:30:00',
      'reason': 'Contrôle annuel',
      'notes': 'RAS',
    });
    expect(visit.reason, 'Contrôle annuel');
    expect(visit.visitDate, DateTime(2024, 4, 10));
    expect(visit.time, const TimeOfDay(hour: 8, minute: 30));
    expect(visit.toInsertJson(), containsPair('visit_time', '08:30'));
  });

  test('a visit can do without a time, as those copied on the phone before there was one', () {
    final visit = VetVisit.fromJson({
      'id': 'vv1',
      'pet_id': 'p1',
      'visit_date': '2024-04-10',
      'reason': 'Contrôle annuel',
    });
    expect(visit.time, isNull);
    // Sent all the same, so that taking a time away persists.
    expect(visit.toInsertJson(), containsPair('visit_time', null));
  });

  test('spentIn adds up what the past visits of a year cost', () {
    VetVisit visit(DateTime date, double? price) =>
        VetVisit(id: '', petId: 'p1', visitDate: date, reason: '', price: price);
    final visits = [
      visit(DateTime(2026, 12, 30), 90),
      visit(DateTime(2026, 12, 25), 45.5),
      visit(DateTime(2026, 3, 2), 60),
      visit(DateTime(2026, 2, 2), null),
      visit(DateTime(2025, 6, 1), null),
    ];
    final now = DateTime(2026, 12, 25, 9);
    // Neither today's nor the one to come.
    expect(spentIn(2026, visits, now: now), 60);
    expect(spentIn(2025, visits, now: now), isNull);
    final thisMorning = VetVisit(
      id: '',
      petId: 'p1',
      visitDate: DateTime(2026, 12, 25),
      time: const TimeOfDay(hour: 7, minute: 30),
      reason: '',
      price: 30,
    );
    expect(spentIn(2026, [...visits, thisMorning], now: now), 90);
  });

  test('the price survives a round trip, even a whole one', () {
    final visit = VetVisit.fromJson({
      'id': 'vv1',
      'pet_id': 'p1',
      'visit_date': '2024-04-10',
      'reason': 'Bilan',
      'price': 45,
      'reimbursed': 30,
    });
    expect((visit.price, visit.reimbursed), (45.0, 30.0));
    expect(visit.toInsertJson(), containsPair('price', 45.0));
    expect(visit.toInsertJson(), containsPair('reimbursed', 30.0));
  });

  test('toInsertJson sends null notes, so that clearing them persists', () {
    final visit = VetVisit(id: '', petId: 'p1', visitDate: DateTime(2024, 4, 10), reason: 'Contrôle annuel');
    final json = visit.toInsertJson();
    expect(json, containsPair('notes', null));
  });
}
