import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/vet_visit.dart';
import 'offline_copies.dart';

class VetVisitsRepository {
  VetVisitsRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  Future<List<VetVisit>> fetchForPet(String petId) async {
    final rows = await _load(
      'vet_visits/$petId',
      () => _client
          .from('vet_visits')
          .select()
          .eq('pet_id', petId)
          .order('visit_date', ascending: false),
    );
    return rows.map((row) => VetVisit.fromJson(row)).toList();
  }

  Future<void> create(VetVisit visit) async {
    await _client.from('vet_visits').upsert(visit.toInsertJson());
  }

  Future<void> update(VetVisit visit) async {
    await _client.from('vet_visits').update(visit.toInsertJson()).eq('id', visit.id);
  }

  Future<void> delete(String id) async {
    await _client.from('vet_visits').delete().eq('id', id);
  }
}
