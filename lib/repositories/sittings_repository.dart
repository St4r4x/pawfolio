import 'package:supabase_flutter/supabase_flutter.dart';

import '../date_only.dart';
import '../models/sitting.dart';
import 'offline_copies.dart';

/// The links that the household gave to those who look after its pets. Never without a
/// connection: a link leads nowhere until the server knows it.
class SittingsRepository {
  SittingsRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  static const _table = 'sittings';

  /// Those that aren't over.
  Future<List<Sitting>> fetchCurrent({required DateTime now}) async {
    final rows = await _load(
      _table,
      () => _client.from(_table).select().gte('until_day', dateOnly(now)).order('from_day'),
    );
    return [for (final row in rows) Sitting.fromJson(row)];
  }

  /// The database chooses what its link ends with.
  Future<Sitting> create(SittingPlan plan) async =>
      Sitting.fromJson(await _client.from(_table).insert(plan.toJson()).select().single());

  /// The link stays the same.
  Future<void> update(String id, SittingPlan plan) async {
    await _client.from(_table).update(plan.toJson()).eq('id', id);
  }

  /// Its link stops working at once. What was ticked with it stays.
  Future<void> stop(String id) async {
    await _client.from(_table).delete().eq('id', id);
  }
}
