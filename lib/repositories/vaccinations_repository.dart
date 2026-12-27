import 'package:supabase_flutter/supabase_flutter.dart';

import '../date_only.dart';
import '../models/vaccination.dart';
import 'change.dart';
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

  /// Changes when the record is due again, and until when that was put off. Without either,
  /// nothing is announced any more.
  Future<void> setReminder(
    String id, {
    required DateTime? due,
    required DateTime? snoozedUntil,
  });
}

class SupabaseVaccinationsRepository implements VaccinationsRepository {
  SupabaseVaccinationsRepository(this._client, {this._load = loadFromServer, SaveChange? save})
    : _save = save ?? saveOn(_client);

  final SupabaseClient _client;
  final LoadRows _load;
  final SaveChange _save;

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
    await _save(Change.put('vaccinations', vaccination.toInsertJson()));
  }

  @override
  Future<void> update(Vaccination vaccination) async {
    await _save(Change.update('vaccinations', vaccination.toInsertJson(), {'id': vaccination.id}));
  }

  @override
  Future<void> delete(String id) async {
    await _save(Change.delete('vaccinations', {'id': id}));
  }

  @override
  Future<void> renew(String previousId, Vaccination renewed) async {
    await _save(Change.renew('vaccinations', previousId, renewed.toInsertJson()));
  }

  @override
  Future<void> snooze(String id, DateTime until) async {
    await _save(Change.update('vaccinations', {'snoozed_until': dateOnly(until)}, {'id': id}));
  }

  @override
  Future<void> setReminder(
    String id, {
    required DateTime? due,
    required DateTime? snoozedUntil,
  }) async {
    await _save(
      Change.update(
        'vaccinations',
        {
          'next_due_date': due == null ? null : dateOnly(due),
          'snoozed_until': snoozedUntil == null ? null : dateOnly(snoozedUntil),
        },
        {'id': id},
      ),
    );
  }
}
