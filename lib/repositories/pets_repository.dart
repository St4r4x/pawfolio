import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/pet.dart';
import '../pet_photos.dart';

abstract class PetsRepository {
  Future<List<Pet>> fetchAll();
  Future<Pet> create(Pet pet);
  Future<Pet> update(Pet pet);

  /// Deletes [pet] with all its health records and its photo.
  Future<void> delete(Pet pet);
}

class SupabasePetsRepository implements PetsRepository {
  SupabasePetsRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Pet>> fetchAll() async {
    final rows = await _client.from('pets').select().order('created_at');
    return rows.map((row) => Pet.fromJson(row)).toList();
  }

  @override
  Future<Pet> create(Pet pet) async {
    final ownerId = _client.auth.currentUser!.id;
    final row = await _client.from('pets').insert(pet.toInsertJson(ownerId: ownerId)).select().single();
    return Pet.fromJson(row);
  }

  @override
  Future<Pet> update(Pet pet) async {
    final row = await _client
        .from('pets')
        .update(pet.toInsertJson(ownerId: pet.ownerId))
        .eq('id', pet.id)
        .select()
        .single();
    return Pet.fromJson(row);
  }

  @override
  Future<void> delete(Pet pet) async {
    await _client.from('pets').delete().eq('id', pet.id);
    final photoPath = petPhotoPath(pet.photoUrl);
    if (photoPath == null) return;
    try {
      await _client.storage.from(petPhotosBucket).remove([photoPath]);
    } catch (error) {
      // The pet itself is gone, so don't report the deletion as failed.
      debugPrint('Could not delete the photo of a deleted pet: $error');
    }
  }
}
