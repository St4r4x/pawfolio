import 'package:flutter/material.dart' show TimeOfDay;

import '../date_only.dart';
import '../formatting.dart';

/// What can be noticed about a pet, by its name in the database.
enum Symptom {
  vomiting('Vomissement'),
  diarrhea('Diarrhée'),
  appetite("Perte d'appétit"),
  thirst('Soif inhabituelle'),
  limping('Boiterie', filming: 'Filme-le de côté au pas, puis quand il vient vers toi.'),
  itching('Démangeaisons'),
  cough('Toux', filming: 'Filme-le quand il tousse : le son aide aussi ton véto.'),
  tiredness('Fatigue'),
  wound('Blessure'),
  behavior('Comportement'),
  seizure(
    'Convulsion',
    filming:
        'Appelle ton véto. Si tu peux filmer sans danger, reste loin de sa gueule, et note '
        'combien de temps ça dure.',
  ),

  /// Anything else, told in the notes. Also what a later version of the app may add.
  other('Observation');

  const Symptom(this.label, {this.filming});

  final String label;

  /// How to film it, for what a vet rarely sees for themselves: it stops on the way there.
  ///
  /// A limp: https://caninearthritis.co.uk ("Taking owner collected videos"). A seizure:
  /// https://www.pdsa.org.uk ("First aid for seizures in pets") and https://www.akc.org ("Dog
  /// seizures: what to do").
  final String? filming;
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
