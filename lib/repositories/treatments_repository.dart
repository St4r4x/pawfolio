import 'package:supabase_flutter/supabase_flutter.dart';

import '../date_only.dart';
import '../doses.dart';
import '../models/treatment.dart';
import 'offline_copies.dart';

class TreatmentsRepository {
  TreatmentsRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  /// With the doses ticked since yesterday: earlier ones are not shown anywhere, and
  /// a treatment for life would bring thousands.
  Future<List<Treatment>> fetchForPet(String petId) async {
    final now = DateTime.now();
    final rows = await _load(
      'treatments/$petId',
      () => _client
          .from('treatments')
          .select('*, treatment_doses(day, number)')
          .eq('pet_id', petId)
          .gte('treatment_doses.day', dateOnly(DateTime(now.year, now.month, now.day - 1)))
          .order('date_given', ascending: false),
    );
    return rows.map((row) => Treatment.fromJson(row)).toList();
  }

  Future<void> create(Treatment treatment) async {
    await _client.from('treatments').upsert(treatment.toInsertJson());
    // One that was deleted comes back as it was.
    if (treatment.given.isNotEmpty) await _tick(treatment.id, treatment.given);
  }

  Future<void> update(Treatment treatment) async {
    await _client.from('treatments').update(treatment.toInsertJson()).eq('id', treatment.id);
  }

  Future<void> delete(String id) async {
    await _client.from('treatments').delete().eq('id', id);
  }

  /// Saves [renewed] and settles the reminder of the record it follows, both
  /// or neither.
  Future<void> renew(String previousId, Treatment renewed) async {
    await _client.rpc<void>(
      'renew_treatment',
      params: {'previous_id': previousId, 'renewed': renewed.toInsertJson()},
    );
  }

  /// Notes that a dose was given. Someone else in the household may just have.
  Future<void> give(String id, Dose dose) =>
      _tick(id, [(day: dose.day, number: dose.number)]);

  Future<void> _tick(String id, Iterable<GivenDose> doses) async {
    await _client.from('treatment_doses').upsert([
      for (final (:day, :number) in doses)
        {'treatment_id': id, 'day': dateOnly(day), 'number': number},
    ], ignoreDuplicates: true);
  }

  /// Takes back [give].
  Future<void> takeBack(String id, Dose dose) async {
    await _client
        .from('treatment_doses')
        .delete()
        .eq('treatment_id', id)
        .eq('day', dateOnly(dose.day))
        .eq('number', dose.number);
  }

  /// Postpones a record's reminder. Its due date stays as it was.
  Future<void> snooze(String id, DateTime until) async {
    await _client
        .from('treatments')
        .update({'snoozed_until': dateOnly(until)})
        .eq('id', id);
  }
}
