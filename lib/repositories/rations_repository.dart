import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ration.dart';
import 'change.dart';
import 'offline_copies.dart';

class RationsRepository {
  RationsRepository(this._client, {this._load = loadFromServer, SaveChange? save})
    : _save = save ?? saveOn(_client);

  final SupabaseClient _client;
  final LoadRows _load;
  final SaveChange _save;

  /// Null until someone says what the pet eats.
  Future<Ration?> fetchForPet(String petId) async {
    final rows = await _load(
      'rations/$petId',
      () => _client.from('rations').select().eq('pet_id', petId),
    );
    return rows.map(Ration.fromJson).firstOrNull;
  }

  Future<void> save(Ration ration) async {
    await _save(Change.put('rations', ration.toJson()));
  }

  Future<void> delete(String petId) async {
    await _save(Change.delete('rations', {'pet_id': petId}));
  }
}
