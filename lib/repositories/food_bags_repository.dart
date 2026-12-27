import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/food_bag.dart';
import 'change.dart';
import 'offline_copies.dart';

class FoodBagsRepository {
  FoodBagsRepository(this._client, {this._load = loadFromServer, SaveChange? save})
    : _save = save ?? saveOn(_client);

  final SupabaseClient _client;
  final LoadRows _load;
  final SaveChange _save;

  static const _table = 'food_bags';

  /// Those of every pet: one may be for several.
  Future<List<FoodBag>> fetchAll() async {
    final rows = await _load(
      _table,
      () => _client.from(_table).select().order('created_at', ascending: true),
    );
    return rows.map(FoodBag.fromJson).toList();
  }

  Future<void> save(FoodBag bag) async {
    await _save(Change.put(_table, bag.toJson()));
  }

  Future<void> delete(String petId) async {
    await _save(Change.delete(_table, {'pet_id': petId}));
  }
}
