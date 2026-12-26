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
          .select('*, treatment_doses(day, number, given_by, given_at)')
          .eq('pet_id', petId)
          .gte('treatment_doses.day', dateOnly(DateTime(now.year, now.month, now.day - 1)))
          .order('date_given', ascending: false),
    );
    return rows.map((row) => Treatment.fromJson(row)).toList();
  }

  Future<void> create(Treatment treatment) async {
    await _client.from('treatments').upsert(treatment.toInsertJson());
    // One that was deleted comes back as it was.
    if (treatment.given.isNotEmpty) {
      await _client.from('treatment_doses').upsert([
        for (final MapEntry(key: dose, value: tick) in treatment.given.entries)
          {
            ..._doseKey(treatment.id, dose.day, dose.number),
            'given_by': tick.by,
            'given_at': tick.at?.toUtc().toIso8601String(),
          },
      ], ignoreDuplicates: true);
      // Each of these was taken off what is left once more.
      if (treatment.stock case final stock?) {
        await _client.from('treatments').update({'stock': stock}).eq('id', treatment.id);
      }
    }
  }

  /// Leaves what is left of it alone, unless it was [counted] again: someone may be ticking
  /// a dose in the meantime.
  Future<void> update(Treatment treatment, {bool counted = false}) async {
    final row = treatment.toInsertJson();
    if (!counted) row.remove('stock');
    await _client.from('treatments').update(row).eq('id', treatment.id);
  }

  /// Adds what was [bought] to what is left.
  Future<void> restock(String id, double bought) async {
    await _client.rpc<void>('restock_treatment', params: {'treatment': id, 'bought': bought});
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

  /// Notes that a dose was given. Someone else in the household may have in the meantime:
  /// what they noted stays, and is returned.
  Future<DoseTick?> give(String id, Dose dose) async {
    // The database adds who and when.
    final key = _doseKey(id, dose.day, dose.number);
    final added = await _client
        .from('treatment_doses')
        .upsert(key, ignoreDuplicates: true)
        .select('number');
    if (added.isNotEmpty) return null;
    return doseTickFromJson(
      await _client.from('treatment_doses').select('given_by, given_at').match(key).single(),
    );
  }

  static Map<String, Object> _doseKey(String id, DateTime day, int number) => {
    'treatment_id': id,
    'day': dateOnly(day),
    'number': number,
  };

  /// Takes back [give].
  Future<void> takeBack(String id, Dose dose) async {
    await _client
        .from('treatment_doses')
        .delete()
        .match(_doseKey(id, dose.day, dose.number));
  }

  /// Postpones a record's reminder. Its due date stays as it was.
  Future<void> snooze(String id, DateTime until) async {
    await _client
        .from('treatments')
        .update({'snoozed_until': dateOnly(until)})
        .eq('id', id);
  }
}
