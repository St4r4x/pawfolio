import 'package:supabase_flutter/supabase_flutter.dart';

import '../date_only.dart';
import '../models/treatment.dart';
import 'offline_copies.dart';

class TreatmentsRepository {
  TreatmentsRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  Future<List<Treatment>> fetchForPet(String petId) async {
    final rows = await _load(
      'treatments/$petId',
      () => _client
          .from('treatments')
          .select()
          .eq('pet_id', petId)
          .order('date_given', ascending: false),
    );
    return rows.map((row) => Treatment.fromJson(row)).toList();
  }

  Future<void> create(Treatment treatment) async {
    await _client.from('treatments').upsert(treatment.toInsertJson());
  }

  Future<void> update(Treatment treatment) async {
    await _client.from('treatments').update(treatment.toInsertJson()).eq('id', treatment.id);
  }

  Future<void> delete(String id) async {
    await _client.from('treatments').delete().eq('id', id);
  }

  /// Saves [renewed] and settles the reminder of the record it follows, both
  /// or neither.
  Future<void> renew(String previousId, Treatment renewed) async {
    await _client.rpc<void>(
      'renew_treatment',
      params: {'previous_id': previousId, 'renewed': renewed.toInsertJson()},
    );
  }

  /// Postpones a record's reminder. Its due date stays as it was.
  Future<void> snooze(String id, DateTime until) async {
    await _client
        .from('treatments')
        .update({'snoozed_until': dateOnly(until)})
        .eq('id', id);
  }
}
