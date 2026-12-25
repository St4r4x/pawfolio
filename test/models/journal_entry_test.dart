import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/journal_entry.dart';

JournalEntry _entry(Symptom symptom, DateTime date) =>
    JournalEntry(id: '$symptom$date', petId: 'p1', date: date, symptom: symptom);

void main() {
  test('an entry goes to the database and comes back', () {
    final entry = JournalEntry(
      id: 'j1',
      petId: 'p1',
      date: DateTime(2026, 12, 23),
      time: const TimeOfDay(hour: 7, minute: 40),
      symptom: Symptom.vomiting,
      notes: 'Deux fois',
    );
    expect(entry.toInsertJson(), {
      'id': 'j1',
      'pet_id': 'p1',
      'noted_on': '2026-12-23',
      'noted_at': '07:40',
      'kind': 'vomiting',
      'notes': 'Deux fois',
    });

    final read = JournalEntry.fromJson({...entry.toInsertJson(), 'noted_at': '07:40:00'});
    expect(read.toInsertJson(), entry.toInsertJson());
  });

  test('a symptom from a later version of the app is still shown', () {
    final entry = JournalEntry.fromJson({
      'id': 'j1',
      'pet_id': 'p1',
      'noted_on': '2026-12-23',
      'noted_at': null,
      'kind': 'sneezing',
      'notes': 'Il éternue',
    });
    expect(entry.symptom, Symptom.other);
    expect(entry.time, isNull);
    expect(entry.notes, 'Il éternue');
  });

  test('recent symptoms are counted, the most frequent first', () {
    final counts = recentSymptoms([
      _entry(Symptom.limping, DateTime(2026, 12, 25)),
      _entry(Symptom.vomiting, DateTime(2026, 12, 20)),
      _entry(Symptom.vomiting, DateTime(2026, 11, 26)),
      _entry(Symptom.cough, DateTime(2026, 11, 25)),
      _entry(Symptom.other, DateTime(2026, 12, 24)),
    ], now: DateTime(2026, 12, 25, 9));

    expect(counts, [(Symptom.vomiting, 2), (Symptom.limping, 1)]);
  });
}
