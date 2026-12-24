import 'package:supabase_flutter/supabase_flutter.dart';

import '../date_only.dart';
import '../models/vaccination.dart';
import 'offline_copies.dart';

abstract class VaccinationsRepository {
  Future<List<Vaccination>> fetchForPet(String petId);

  /// Safe to call again after a lost answer: the id is chosen by the app.
  Future<void> create(Vaccination vaccination);
  Future<void> update(Vaccination vaccination);
  Future<void> delete(String id);

  /// Saves [renewed] and settles the reminder of the record it follows, both
  /// or neither.
  Future<void> renew(String previousId, Vaccination renewed);

  /// Postpones a record's reminder. Its due date stays as it was.
  Future<void> snooze(String id, DateTime until);
}

class SupabaseVaccinationsRepository implements VaccinationsRepository {
  SupabaseVaccinationsRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  @override
  Future<List<Vaccination>> fetchForPet(String petId) async {
    final rows = await _load(
      'vaccinations/$petId',
      () => _client
          .from('vaccinations')
          .select()
          .eq('pet_id', petId)
          .order('date_administered', ascending: false),
    );
    return rows.map((row) => Vaccination.fromJson(row)).toList();
  }

  @override
  Future<void> create(Vaccination vaccination) async {
    await _client.from('vaccinations').upsert(vaccination.toInsertJson());
  }

  @override
  Future<void> update(Vaccination vaccination) async {
    await _client.from('vaccinations').update(vaccination.toInsertJson()).eq('id', vaccination.id);
  }

  @override
  Future<void> delete(String id) async {
    await _client.from('vaccinations').delete().eq('id', id);
  }

  @override
  Future<void> renew(String previousId, Vaccination renewed) async {
    await _client.rpc<void>(
      'renew_vaccination',
      params: {'previous_id': previousId, 'renewed': renewed.toInsertJson()},
    );
  }

  @override
  Future<void> snooze(String id, DateTime until) async {
    await _client
        .from('vaccinations')
        .update({'snoozed_until': dateOnly(until)})
        .eq('id', id);
  }
}
