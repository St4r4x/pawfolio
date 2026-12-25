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

  test('toInsertJson sends null notes, so that clearing them persists', () {
    final visit = VetVisit(id: '', petId: 'p1', visitDate: DateTime(2024, 4, 10), reason: 'Contrôle annuel');
    final json = visit.toInsertJson();
    expect(json, containsPair('notes', null));
  });
}
