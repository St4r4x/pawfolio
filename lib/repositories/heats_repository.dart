import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/heat.dart';
import 'change.dart';
import 'offline_copies.dart';

class HeatsRepository {
  HeatsRepository(this._client, {this._load = loadFromServer, SaveChange? save})
    : _save = save ?? saveOn(_client);

  final SupabaseClient _client;
  final LoadRows _load;
  final SaveChange _save;

  /// The most recent first.
  Future<List<Heat>> fetchForPet(String petId) async {
    final rows = await _load(
      'heats/$petId',
      () => _client
          .from('heats')
          .select()
          .eq('pet_id', petId)
          .order('started_on', ascending: false)
          .order('created_at', ascending: false),
    );
    return rows.map(Heat.fromJson).toList();
  }

  Future<void> create(Heat heat) async {
    await _save(Change.put('heats', heat.toInsertJson()));
  }

  Future<void> update(Heat heat) async {
    await _save(Change.update('heats', heat.toInsertJson(), {'id': heat.id}));
  }

  Future<void> delete(String id) async {
    await _save(Change.delete('heats', {'id': id}));
  }
}
