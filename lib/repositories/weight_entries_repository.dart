import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/weight_entry.dart';
import 'offline_copies.dart';

class WeightEntriesRepository {
  WeightEntriesRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  Future<List<WeightEntry>> fetchForPet(String petId) async {
    final rows = await _load(
      'weight_entries/$petId',
      () => _client
          .from('weight_entries')
          .select()
          .eq('pet_id', petId)
          .order('recorded_at', ascending: false),
    );
    return rows.map((row) => WeightEntry.fromJson(row)).toList();
  }

  Future<void> create(WeightEntry entry) async {
    await _client.from('weight_entries').insert(entry.toInsertJson());
  }

  Future<void> update(WeightEntry entry) async {
    await _client.from('weight_entries').update(entry.toInsertJson()).eq('id', entry.id);
  }

  Future<void> delete(String id) async {
    await _client.from('weight_entries').delete().eq('id', id);
  }
}
