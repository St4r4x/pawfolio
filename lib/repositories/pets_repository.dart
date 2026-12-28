import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../body_shape.dart';
import '../date_only.dart';
import '../models/pet.dart';
import '../models/pet_document.dart';
import '../pet_photos.dart';
import '../weights.dart';
import 'change.dart';
import 'documents_repository.dart';
import 'offline_copies.dart';

abstract class PetsRepository {
  Future<List<Pet>> fetchAll();
  Future<Pet> create(Pet pet);
  Future<void> update(Pet pet);

  /// Sets the range a pet's weight should stay in, or removes it.
  Future<void> setTargetWeight(String petId, WeightRange? range);

  /// Sets whether a pet was too thin or too round the last time someone checked, or forgets it.
  Future<void> setBodyCheck(String petId, BodyCheck? check);

  /// Sets what someone looking after a pet has to know.
  Future<void> setCare(String petId, PetCare care);

  /// Sets when to be reminded to weigh a pet, or stops reminding.
  Future<void> setWeighing(String petId, WeighingPlan? plan);

  /// Puts off the next weighing, and no other.
  Future<void> postponeWeighing(String petId, DateTime until);

  /// Keeps a pet's page once it died, without its reminders. Null takes that back.
  Future<void> setDiedOn(String petId, DateTime? date);

  /// Deletes [pet] with all its health records, its photo and its documents.
  Future<void> delete(Pet pet);
}

class SupabasePetsRepository implements PetsRepository {
  SupabasePetsRepository(this._client, {this._load = loadFromServer, SaveChange? save})
    : _save = save ?? saveOn(_client);

  final SupabaseClient _client;
  final LoadRows _load;
  final SaveChange _save;

  Future<void> _change(String petId, Map<String, dynamic> values) =>
      _save(Change.update('pets', values, {'id': petId}));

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
  Future<void> update(Pet pet) => _change(pet.id, pet.toInsertJson(ownerId: pet.ownerId));

  @override
  Future<void> setTargetWeight(String petId, WeightRange? range) =>
      _change(petId, {'target_weight_min': range?.min, 'target_weight_max': range?.max});

  @override
  Future<void> setBodyCheck(String petId, BodyCheck? check) => _change(petId, {
    'body_shape': check?.shape.name,
    'body_shape_on': check == null ? null : dateOnly(check.on),
  });

  @override
  Future<void> setCare(String petId, PetCare care) => _change(petId, {
    'meals': care.meals,
    'habits': care.habits,
    'care_contact': care.contact,
  });

  @override
  Future<void> setWeighing(String petId, WeighingPlan? plan) => _change(petId, {
    'weigh_every': plan?.every.name,
    'weighing_from': plan == null ? null : dateOnly(plan.from),
  });

  @override
  Future<void> postponeWeighing(String petId, DateTime until) =>
      _change(petId, {'weighing_from': dateOnly(until)});

  @override
  Future<void> setDiedOn(String petId, DateTime? date) =>
      _change(petId, {'died_on': date == null ? null : dateOnly(date)});

  @override
  Future<void> delete(Pet pet) async {
    // Listed first: the rows that name the files go away with the pet.
    final documents = await _client.from('documents').select('path').eq('pet_id', pet.id);
    await _client.from('pets').delete().eq('id', pet.id);
    await _deleteFiles(petPhotosBucket, [?petPhotoPath(pet.photoUrl)]);
    await _deleteFiles(petDocumentsBucket, [
      for (final row in documents)
        for (final path in [row['path'] as String]) ...[
          path,
          if (path.endsWith('.mp4')) PetDocument.pictureOfVideo(path),
        ],
    ]);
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
