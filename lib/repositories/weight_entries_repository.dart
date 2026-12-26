import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/weight_entry.dart';
import 'change.dart';
import 'offline_copies.dart';

class WeightEntriesRepository {
  WeightEntriesRepository(this._client, {this._load = loadFromServer, SaveChange? save})
    : _save = save ?? saveOn(_client);

  final SupabaseClient _client;
  final LoadRows _load;
  final SaveChange _save;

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
    await _save(Change.put('weight_entries', entry.toInsertJson()));
  }

  Future<void> update(WeightEntry entry) async {
    await _save(Change.update('weight_entries', entry.toInsertJson(), {'id': entry.id}));
  }

  Future<void> delete(String id) async {
    await _save(Change.delete('weight_entries', {'id': id}));
  }
}
