import 'package:supabase_flutter/supabase_flutter.dart';

import '../date_only.dart';
import '../doses.dart';
import '../models/treatment.dart';
import 'change.dart';
import 'offline_copies.dart';

class TreatmentsRepository {
  TreatmentsRepository(this._client, {this._load = loadFromServer, SaveChange? save})
    : _save = save ?? saveOn(_client);

  final SupabaseClient _client;
  final LoadRows _load;
  final SaveChange _save;

  /// With the doses ticked since yesterday: earlier ones are not shown anywhere, and
  /// a treatment for life would bring thousands.
  Future<List<Treatment>> fetchForPet(String petId) async {
    final now = DateTime.now();
    final rows = await _load(
      'treatments/$petId',
      () => _client
          .from('treatments')
          .select('*, treatment_doses(day, number, given_by, given_at, sitter)')
          .eq('pet_id', petId)
          .gte('treatment_doses.day', dateOnly(DateTime(now.year, now.month, now.day - 1)))
          .order('date_given', ascending: false),
    );
    return rows.map((row) => Treatment.fromJson(row)).toList();
  }

  Future<void> create(Treatment treatment) async {
    await _save(Change.put('treatments', treatment.toInsertJson()));
    // One that was deleted comes back as it was.
    if (treatment.given.isNotEmpty) {
      for (final MapEntry(key: dose, value: tick) in treatment.given.entries) {
        await _save(
          Change.give(
            _doseKey(treatment.id, dose.day, dose.number),
            tick: {
              'given_by': tick.by,
              'given_at': tick.at?.toUtc().toIso8601String(),
              'sitter': tick.sitter,
            },
          ),
        );
      }
      // Each of these was taken off what is left once more.
      if (treatment.stock case final stock?) {
        await _save(Change.update('treatments', {'stock': stock}, {'id': treatment.id}));
      }
    }
  }

  /// Leaves what is left of it alone, unless it was [counted] again: someone may be ticking
  /// a dose in the meantime.
  Future<void> update(Treatment treatment, {bool counted = false}) async {
    final row = treatment.toInsertJson();
    if (!counted) row.remove('stock');
    await _save(Change.update('treatments', row, {'id': treatment.id}));
  }

  /// Adds what was [bought] to what is left. Unlike the rest, not without a connection: see
  /// [Change].
  Future<void> restock(String id, double bought) async {
    await _client.rpc<void>('restock_treatment', params: {'treatment': id, 'bought': bought});
  }

  Future<void> delete(String id) async {
    await _client.from('treatments').delete().eq('id', id);
  }

  /// Saves [renewed] and settles the reminder of the record it follows, both
  /// or neither.
  Future<void> renew(String previousId, Treatment renewed) async {
    await _save(Change.renew('treatments', previousId, renewed.toInsertJson()));
  }

  /// Notes that a dose was given. Someone else in the household may have in the meantime:
  /// what they noted stays, and is returned. Without a connection, nobody knows yet.
  Future<DoseTick?> give(String id, Dose dose) async {
    final before = await _save(Change.give(_doseKey(id, dose.day, dose.number)));
    return before == null ? null : doseTickFromJson(before);
  }

  static Map<String, Object> _doseKey(String id, DateTime day, int number) => {
    'treatment_id': id,
    'day': dateOnly(day),
    'number': number,
  };

  /// Takes back [give].
  Future<void> takeBack(String id, Dose dose) async {
    await _save(Change.delete(Change.dosesTable, _doseKey(id, dose.day, dose.number)));
  }

  /// Postpones a record's reminder. Its due date stays as it was.
  Future<void> snooze(String id, DateTime until) async {
    await _save(Change.update('treatments', {'snoozed_until': dateOnly(until)}, {'id': id}));
  }

  /// Changes when the record is due again, and until when that was put off. Without either,
  /// nothing is announced any more.
  Future<void> setReminder(
    String id, {
    required DateTime? due,
    required DateTime? snoozedUntil,
  }) async {
    await _save(
      Change.update(
        'treatments',
        {
          'next_due_date': due == null ? null : dateOnly(due),
          'snoozed_until': snoozedUntil == null ? null : dateOnly(snoozedUntil),
        },
        {'id': id},
      ),
    );
  }
}
