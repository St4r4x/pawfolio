import 'package:supabase_flutter/supabase_flutter.dart';

import '../date_only.dart';
import '../error_message.dart';
import '../models/treatment.dart';
import '../reminders.dart';
import 'offline_copies.dart';

class RemindersRepository {
  RemindersRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  /// What is due, and the next dose of each treatment over several days.
  Future<List<DueItem>> fetchUpcoming(Map<String, String> petNamesById, {DateTime? now}) async {
    // Unlike the other kind of wait, this one fails with the error itself, which
    // errorMessage knows about.
    final [due, doses] = await Future.wait([
      _fetchDue(petNamesById),
      _fetchDoses(petNamesById, now ?? DateTime.now()),
    ]);
    return [...due, ...doses];
  }

  Future<List<DueItem>> _fetchDoses(Map<String, String> petNamesById, DateTime now) async {
    final yesterday = dateOnly(DateTime(now.year, now.month, now.day - 1));
    final Rows rows;
    try {
      rows = await _load(
        'courses',
        () => _client
            .from('treatments')
            .select('*, treatment_doses(day, number)')
            .not('dose_times', 'is', null)
            .or('last_day.is.null,last_day.gte.$yesterday')
            .gte('treatment_doses.day', yesterday),
      );
    } catch (error) {
      if (!isUnreachable(error)) rethrow;
      // Neither an answer nor a copy: the app was just updated, or installed. That
      // is no reason to hide the other reminders, which have their own. These come
      // with the first answer.
      return const [];
    }
    return [
      for (final course in rows.map(Treatment.fromJson))
        ?DueItem.nextDose(course, petName: petNamesById[course.petId] ?? '?', now: now),
    ];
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
