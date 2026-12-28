import '../care_sheet.dart';
import '../date_only.dart';
import '../doses.dart';
import '../formatting.dart';
import '../reminders.dart';
import 'care_routine.dart';
import 'favorite_vet.dart';
import 'moment.dart';
import 'pet.dart';
import 'treatment.dart';

/// Everything a sitter's link opens: see sitter_sheet() in the database.
class SitterSheet {
  const SitterSheet({
    required this.sitter,
    required this.from,
    required this.until,
    required this.pets,
    this.host,
    this.vet,
  });

  /// Whoever has the link, as they were called when it was made.
  final String sitter;

  /// The first name of whoever made it.
  final String? host;

  /// The first and the last day.
  final DateTime from;
  final DateTime until;

  /// Whom to call. Null when nobody was chosen.
  final FavoriteVet? vet;
  final List<PetInCare> pets;

  /// The page can be read before, but there is nothing to tick yet.
  bool hasBegun({DateTime? now}) => daysUntil(from, now: now) <= 0;

  /// The numbers to call, each once: most people write the same for all their pets.
  List<String> get contacts => {for (final it in pets) ?it.pet.care.contact}.toList();

  factory SitterSheet.fromJson(Map<String, dynamic> json) => SitterSheet(
    sitter: json['sitter'] as String,
    host: json['host'] as String?,
    from: DateTime.parse(json['from_day'] as String),
    until: DateTime.parse(json['until_day'] as String),
    vet: switch (json['vet']) {
      final Map<String, dynamic> vet => FavoriteVet.fromJson(vet),
      _ => null,
    },
    pets: [for (final pet in _rows(json['pets'])) PetInCare.fromJson(pet)],
  );
}

/// One of the pets that a sitter looks after, and what there is to do for it.
class PetInCare {
  const PetInCare({
    required this.pet,
    this.mealsPerDay,
    this.moments = const [],
    this.treatments = const [],
    this.reminders = const [],
  });

  final Pet pet;

  /// How many times a day it eats, when that is known.
  final int? mealsPerDay;

  /// Its meals and walks of the last days, the latest first.
  final List<Moment> moments;

  /// Those given over several days, and those due during the stay.
  final List<Treatment> treatments;

  /// What else is due: a treatment to give once, an appointment, its litter…
  final List<DueItem> reminders;

  factory PetInCare.fromJson(Map<String, dynamic> json) {
    // Whose it is says nothing that a sitter should know.
    final pet = Pet.fromJson({...json, 'owner_id': ''});
    return PetInCare(
      pet: pet,
      mealsPerDay: json['meals_per_day'] as int?,
      moments: [for (final moment in _rows(json['moments'])) ?Moment.fromJson(moment)],
      treatments: [for (final course in _rows(json['treatments'])) Treatment.fromJson(course)],
      reminders: [
        for (final due in _rows(json['reminders']))
          // From a later version of the app.
          if (ReminderSource.fromJson(due['source']) case final source?)
            DueItem(
              petId: pet.id,
              petName: pet.name,
              label: due['label'] as String,
              dueDate: DateTime.parse(due['due_date'] as String),
              time: parseTime(due['due_time'] as String?),
              source: source,
              recordId: due['record_id'] as String,
              amount: due['amount'] as String?,
            ),
        for (final routine in _rows(json['routines']))
          DueItem.routine(CareRoutine.fromJson(routine), petName: pet.name),
      ],
    );
  }

  /// What is left to do from today, or from the first day, until the last one.
  List<CareTask> tasksOf(SitterSheet sheet, {required DateTime now}) => careTasks(
    reminders: reminders,
    treatments: treatments,
    now: now,
    from: sheet.hasBegun(now: now) ? now : sheet.from,
    until: sheet.until,
  );

  /// The doses of the day, in order. Yesterday's last one is among them as long as it can
  /// still be given.
  List<(Treatment, Dose)> dosesOf(DateTime now) => [
    for (final course in treatments) ...[
      if (course.dosesToCome(now: now).firstOrNull case final late?
          when daysUntil(late.day, now: now) < 0)
        (course, late),
      for (final dose in course.dosesOn(now)) (course, dose),
    ],
  ]..sort((a, b) => a.$2.at.compareTo(b.$2.at));
}

Iterable<Map<String, dynamic>> _rows(Object? json) =>
    (json as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();
