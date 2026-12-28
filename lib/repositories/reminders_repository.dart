import 'package:supabase_flutter/supabase_flutter.dart';

import '../date_only.dart';
import '../error_message.dart';
import '../models/treatment.dart';
import '../reminders.dart';
import '../weights.dart';
import 'care_routines_repository.dart';
import 'offline_copies.dart';

class RemindersRepository {
  RemindersRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  /// What is due, the next dose of each treatment over several days, those to buy again,
  /// the next weighings, and what is done again and again.
  Future<List<DueItem>> fetchUpcoming(Map<String, String> petNamesById, {DateTime? now}) async {
    // Unlike the other kind of wait, this one fails with the error itself, which
    // errorMessage knows about.
    final all = await Future.wait([
      _fetchDue(petNamesById),
      _fetchDoses(petNamesById, now ?? DateTime.now()),
      _fetchWeighings(petNamesById),
      _fetchRoutines(petNamesById, now ?? DateTime.now()),
    ]);
    return [for (final items in all) ...items];
  }

  Future<List<DueItem>> _fetchDoses(Map<String, String> petNamesById, DateTime now) async {
    final yesterday = dateOnly(DateTime(now.year, now.month, now.day - 1));
    final rows = await _loadIfPossible(
      'courses',
      () => _client
          .from('treatments')
          .select('*, treatment_doses(day, number, given_by, given_at, sitter)')
          .or('dose_times.not.is.null,spaced_times.not.is.null')
          .or('last_day.is.null,last_day.gte.$yesterday')
          .gte('treatment_doses.day', yesterday),
    );
    return [
      for (final course in rows.map(Treatment.fromJson))
        if (petNamesById[course.petId] ?? '?' case final petName) ...[
          ?DueItem.nextDose(course, petName: petName, now: now),
          ?DueItem.restock(course, petName: petName, now: now),
        ],
    ];
  }

  /// Not in the view with the others: versions of the app from before would not know what
  /// to make of them.
  Future<List<DueItem>> _fetchWeighings(Map<String, String> petNamesById) async {
    final rows = await _loadIfPossible(
      'weighings',
      () => _client
          .from('pets')
          .select('id, weigh_every, weighing_from, weight_entries(recorded_at)')
          .not('weigh_every', 'is', null)
          .order('recorded_at', referencedTable: 'weight_entries')
          .limit(1, referencedTable: 'weight_entries'),
    );
    return [
      for (final row in rows)
        if (WeighingRhythm.fromJson(row['weigh_every']) case final every?)
          DueItem.weighing(
            (every: every, from: DateTime.parse(row['weighing_from'] as String)),
            petId: row['id'] as String,
            petName: petNamesById[row['id']] ?? '?',
            last: switch (row['weight_entries']) {
              [final entry, ...] => DateTime.parse(entry['recorded_at'] as String),
              _ => null,
            },
          ),
    ];
  }

  Future<List<DueItem>> _fetchRoutines(Map<String, String> petNamesById, DateTime now) async => [
    for (final routine in await CareRoutinesRepository.fetchAllFrom(_client, _loadIfPossible))
      DueItem.routine(routine, petName: petNamesById[routine.petId] ?? '?', now: now),
  ];

  /// Nothing without an answer nor a copy: the app was just updated, or installed. That
  /// is no reason to hide the other reminders, which have their own copy. These come
  /// with the first answer.
  Future<Rows> _loadIfPossible(String name, Future<Rows> Function() fetch) async {
    try {
      return await _load(name, fetch);
    } catch (error) {
      if (!isUnreachable(error)) rethrow;
      return const [];
    }
  }

  Future<List<DueItem>> _fetchDue(Map<String, String> petNamesById) async {
    final rows = await _load(
      'upcoming_reminders',
      () => _client
          .from('upcoming_reminders')
          .select('pet_id, label, due_date, due_time, source, record_id, amount'),
    );
    return rows.map((row) {
      final petId = row['pet_id'] as String;
      return DueItem(
        petId: petId,
        petName: petNamesById[petId] ?? '?',
        label: row['label'] as String,
        dueDate: DateTime.parse(row['due_date'] as String),
        time: parseTime(row['due_time'] as String?),
        source: ReminderSource.fromJson(row['source'])!,
        recordId: row['record_id'] as String,
        amount: row['amount'] as String?,
      );
    }).toList();
  }
}
