import 'package:supabase_flutter/supabase_flutter.dart';

import '../date_only.dart';
import '../reminders.dart';
import 'offline_copies.dart';

class RemindersRepository {
  RemindersRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  Future<List<DueItem>> fetchUpcoming(Map<String, String> petNamesById) async {
    final rows = await _load(
      'upcoming_reminders',
      () => _client
          .from('upcoming_reminders')
          .select('pet_id, label, due_date, due_time, source, record_id'),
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
      );
    }).toList();
  }
}
