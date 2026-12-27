import 'package:supabase_flutter/supabase_flutter.dart';

import '../date_only.dart';
import '../models/favorite_vet.dart';
import '../vets/vet_clinic.dart';
import 'offline_copies.dart';

class FavoriteVetsRepository {
  FavoriteVetsRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  Future<List<FavoriteVet>> fetchAll() async {
    final rows = await _load(
      'favorite_vets',
      () => _client.from('favorite_vets').select().order('name'),
    );
    return rows.map(FavoriteVet.fromJson).toList();
  }

  /// The database fills in the owner.
  Future<void> add(VetClinic clinic) async {
    await _client.from('favorite_vets').insert({
      'place_id': clinic.id,
      'name': clinic.name,
      'address': clinic.address,
      'phone': clinic.phone,
      'on_call_phone': clinic.onCallPhone,
      'website': clinic.website,
      'latitude': clinic.latitude,
      'longitude': clinic.longitude,
      ..._hours(clinic),
    });
  }

  /// Keeps what a search just said about when [clinic] is open, for all of its copies.
  Future<void> noteHours(VetClinic clinic) async {
    await _client.from('favorite_vets').update(_hours(clinic)).eq('place_id', clinic.id);
  }

  /// Keeps the site that a search just found for [clinic], unless one was typed.
  Future<void> noteWebsite(VetClinic clinic) async {
    await _client
        .from('favorite_vets')
        .update({'website': clinic.website})
        .eq('place_id', clinic.id)
        .isFilter('website', null);
  }

  static Map<String, Object?> _hours(VetClinic clinic) => {
    'opening_hours': clinic.hours,
    'takes_emergencies': clinic.takesEmergencies,
    'hours_seen_on': clinic.saysWhen ? dateOnly(DateTime.now()) : null,
  };

  /// Two people of a household may each have added the same clinic: a change
  /// applies to both copies, and so does [remove]. The opening hours stay: they aren't typed.
  Future<void> update(FavoriteVet vet) async {
    await _client
        .from('favorite_vets')
        .update({
          'name': vet.clinic.name,
          'address': vet.clinic.address,
          'phone': vet.clinic.phone,
          'on_call_phone': vet.clinic.onCallPhone,
          'website': vet.clinic.website,
        })
        .eq('place_id', vet.clinic.id);
  }

  /// Makes the clinic with this [placeId] the one offered first, in place of any other.
  /// Null leaves none.
  Future<void> setMain(String? placeId) async {
    await _client.rpc<void>('set_main_vet', params: {'main_place_id': placeId});
  }

  /// Visits to this vet and vaccines are kept, without its name.
  Future<void> remove(FavoriteVet vet) async {
    await _client.from('favorite_vets').delete().eq('place_id', vet.clinic.id);
  }
}
