import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/favorite_vet.dart';
import '../vets/vet_clinic.dart';

class FavoriteVetsRepository {
  FavoriteVetsRepository(this._client);

  final SupabaseClient _client;

  Future<List<FavoriteVet>> fetchAll() async {
    final rows = await _client.from('favorite_vets').select().order('name');
    return rows.map(FavoriteVet.fromJson).toList();
  }

  /// The database fills in the owner.
  Future<void> add(VetClinic clinic) async {
    await _client.from('favorite_vets').insert({
      'place_id': clinic.id,
      'name': clinic.name,
      'address': clinic.address,
      'phone': clinic.phone,
      'latitude': clinic.latitude,
      'longitude': clinic.longitude,
    });
  }

  /// Two people of a household may each have added the same clinic: a change
  /// applies to both copies, and so does [remove].
  Future<void> update(FavoriteVet vet) async {
    await _client
        .from('favorite_vets')
        .update({
          'name': vet.clinic.name,
          'address': vet.clinic.address,
          'phone': vet.clinic.phone,
        })
        .eq('place_id', vet.clinic.id);
  }

  /// Visits to this vet are kept, without its name.
  Future<void> remove(FavoriteVet vet) async {
    await _client.from('favorite_vets').delete().eq('place_id', vet.clinic.id);
  }
}
