import 'dart:math';

import 'album.dart';
import 'formatting.dart';
import 'models/pet.dart';
import 'models/pet_document.dart';
import 'providers/pet_records_provider.dart';
import 'weights.dart';

/// A pet's year, told in a picture for the family: its photos, how much it grew, and how
/// often it was looked after. Nothing about its illnesses or what it cost: the picture goes
/// around.
class PetYear {
  const PetYear._(this.pet, this.year, {required this.photos, required this.age, required this.facts});

  factory PetYear.of(Pet pet, PetRecords records, int year, {required DateTime now}) {
    bool isIn(DateTime day) => day.year == year && daysUntil(day, now: now) <= 0;
    final end = [DateTime(year, 12, 31), now, ?pet.diedOn].reduce((a, b) => a.isBefore(b) ? a : b);
    final visits = records.vetVisits
        .where((visit) => visit.visitDate.year == year && visit.isOver(now: now))
        .length;
    final vaccines = records.vaccinations.where((it) => isIn(it.dateAdministered)).length;
    final photos = [
      for (final photo in albumIn(records.documents))
        if (photo.takenOn!.year == year) photo,
    ];
    return PetYear._(
      pet,
      year,
      photos: photos,
      age: pet.birthDate == null || end.isBefore(pet.birthDate!)
          ? null
          : ageLabel(pet.birthDate!, now: end, approximate: pet.birthDateApproximate),
      facts: [
        ?_weight(pet, records, year),
        // "rendez-vous" is the same for several.
        if (visits > 0) ('$visits', 'rendez-vous'),
        if (vaccines > 0) ('$vaccines', vaccines == 1 ? 'vaccin' : 'vaccins'),
        if (photos.length > 1) ('${photos.length}', 'photos'),
      ],
    );
  }

  final Pet pet;
  final int year;

  /// Those of its album, the latest first.
  final List<PetDocument> photos;

  /// How old it was at the end of it. Null when nobody knows.
  final String? age;

  /// What there is to say in a few numbers, each with what it counts.
  final List<(String, String)> facts;

  /// "Rex en 2026"
  String get title => '${pet.name} en $year';

  /// "Berger Allemand · 5 ans"
  String get description => [pet.breed ?? speciesLabel(pet.species), ?age].join(' · ');

  /// What it weighed in the end, and how far that is from where the year started: the last
  /// weighing before it, or else its first.
  static (String, String)? _weight(Pet pet, PetRecords records, int year) {
    final before = records.weights.where((entry) => entry.recordedAt.year < year).firstOrNull;
    final during = records.weights.where((entry) => entry.recordedAt.year == year);
    if (during.isEmpty) return null;
    final unit = WeightUnit.of(pet.species);
    final last = during.first.weightKg;
    final first = before ?? (during.length > 1 ? during.last : null);
    if (first == null) return (unit.label(last), 'sur la balance');
    final change = last - first.weightKg;
    // As much as a meal weighs.
    if (change.abs() < first.weightKg / 100) return (unit.label(last), "stable dans l'année");
    return (
      unit.label(last),
      "${change > 0 ? '+' : '−'}${unit.label(change.abs())} dans l'année",
    );
  }
}

/// The years there is something to tell about, the latest first.
List<int> yearsToTell(PetRecords records, {required DateTime now}) => {
  for (final photo in albumIn(records.documents)) photo.takenOn!.year,
  for (final visit in records.vetVisits)
    if (visit.isOver(now: now)) visit.visitDate.year,
  for (final vaccination in records.vaccinations) vaccination.dateAdministered.year,
  for (final weight in records.weights) weight.recordedAt.year,
}.where((year) => year <= now.year).toList()..sort((a, b) => b.compareTo(a));

/// Which of [years] to start with: the last one. In January, that is the one that just ended,
/// even when the new one has begun to be told.
int yearToTell(Iterable<int> years, {required DateTime now}) =>
    now.month == 1 && years.contains(now.year - 1) ? now.year - 1 : years.fold(0, max);
