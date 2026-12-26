import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ration.dart';
import 'offline_copies.dart';

class RationsRepository {
  RationsRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  /// Null until someone says what the pet eats.
  Future<Ration?> fetchForPet(String petId) async {
    final rows = await _load(
      'rations/$petId',
      () => _client.from('rations').select().eq('pet_id', petId),
    );
    return rows.map(Ration.fromJson).firstOrNull;
  }

  Future<void> save(Ration ration) async {
    await _client.from('rations').upsert(ration.toJson());
  }

  Future<void> delete(String petId) async {
    await _client.from('rations').delete().eq('pet_id', petId);
  }
}
