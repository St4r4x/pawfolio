import 'package:flutter/material.dart' show TimeOfDay;

import '../date_only.dart';
import '../formatting.dart';

/// What can be noticed about a pet, by its name in the database.
enum Symptom {
  vomiting('Vomissement'),
  diarrhea('Diarrhée'),
  appetite("Perte d'appétit"),
  thirst('Soif inhabituelle'),
  limping('Boiterie'),
  itching('Démangeaisons'),
  cough('Toux'),
  tiredness('Fatigue'),
  wound('Blessure'),
  behavior('Comportement'),
  seizure('Convulsion'),

  /// Anything else, told in the notes. Also what a later version of the app may add.
  other('Observation');

  const Symptom(this.label);

  final String label;
}

/// Something that happened between two visits, to tell the vet about.
class JournalEntry {
  const JournalEntry({
    required this.id,
    required this.petId,
    required this.date,
    required this.symptom,
    this.time,
    this.notes,
  });

  final String id;
  final String petId;
  final DateTime date;

  /// Null when nobody remembers.
  final TimeOfDay? time;
  final Symptom symptom;
  final String? notes;

  factory JournalEntry.fromJson(Map<String, dynamic> json) => JournalEntry(
    id: json['id'] as String,
    petId: json['pet_id'] as String,
    date: DateTime.parse(json['noted_on'] as String),
    time: parseTime(json['noted_at'] as String?),
    symptom: Symptom.values.asNameMap()[json['kind']] ?? Symptom.other,
    notes: json['notes'] as String?,
  );

  Map<String, dynamic> toInsertJson() => {
    'id': id,
    'pet_id': petId,
    'noted_on': dateOnly(date),
    'noted_at': time == null ? null : timeOnly(time!),
    'kind': symptom.name,
    'notes': notes,
  };
}

/// How far back a vet usually asks.
const recentDays = 30;

/// How many times each symptom was noted these last [recentDays], the most frequent
/// first. An observation can be about anything: counting them says nothing.
List<(Symptom, int)> recentSymptoms(Iterable<JournalEntry> entries, {DateTime? now}) {
  final counts = <Symptom, int>{};
  for (final entry in entries) {
    if (entry.symptom == Symptom.other || -daysUntil(entry.date, now: now) >= recentDays) continue;
    counts.update(entry.symptom, (count) => count + 1, ifAbsent: () => 1);
  }
  return [for (final MapEntry(:key, :value) in counts.entries) (key, value)]
    ..sort((a, b) => b.$2.compareTo(a.$2));
}
