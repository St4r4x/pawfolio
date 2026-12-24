import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/pet.dart';
import '../pet_photos.dart';
import '../weights.dart';
import 'documents_repository.dart';
import 'offline_copies.dart';

abstract class PetsRepository {
  Future<List<Pet>> fetchAll();
  Future<Pet> create(Pet pet);
  Future<Pet> update(Pet pet);

  /// Sets the range a pet's weight should stay in, or removes it.
  Future<void> setTargetWeight(String petId, WeightRange? range);

  /// Sets what someone looking after a pet has to know.
  Future<void> setCare(String petId, PetCare care);

  /// Deletes [pet] with all its health records, its photo and its documents.
  Future<void> delete(Pet pet);
}

class SupabasePetsRepository implements PetsRepository {
  SupabasePetsRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  @override
  Future<List<Pet>> fetchAll() async {
    final rows = await _load(
      'pets',
      () => _client.from('pets').select().order('created_at'),
    );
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
  Future<void> setTargetWeight(String petId, WeightRange? range) async {
    await _client
        .from('pets')
        .update({'target_weight_min': range?.min, 'target_weight_max': range?.max})
        .eq('id', petId);
  }

  @override
  Future<void> setCare(String petId, PetCare care) async {
    await _client
        .from('pets')
        .update({'meals': care.meals, 'habits': care.habits, 'care_contact': care.contact})
        .eq('id', petId);
  }

  @override
  Future<void> delete(Pet pet) async {
    // Listed first: the rows that name the files go away with the pet.
    final documents = await _client.from('documents').select('path').eq('pet_id', pet.id);
    await _client.from('pets').delete().eq('id', pet.id);
    await _deleteFiles(petPhotosBucket, [?petPhotoPath(pet.photoUrl)]);
    await _deleteFiles(petDocumentsBucket, [for (final row in documents) row['path'] as String]);
  }

  Future<void> _deleteFiles(String bucket, List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await _client.storage.from(bucket).remove(paths);
    } catch (error) {
      // The pet itself is gone, so don't report the deletion as failed.
      debugPrint('Could not delete the files of a deleted pet: $error');
    }
  }
}
