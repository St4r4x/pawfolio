import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/expense.dart';
import 'change.dart';
import 'offline_copies.dart';

class ExpensesRepository {
  ExpensesRepository(this._client, {this._load = loadFromServer, SaveChange? save})
    : _save = save ?? saveOn(_client);

  final SupabaseClient _client;
  final LoadRows _load;
  final SaveChange _save;

  /// The most recent first.
  Future<List<Expense>> fetchForPet(String petId) async {
    final rows = await _load(
      'expenses/$petId',
      () => _client
          .from('expenses')
          .select()
          .eq('pet_id', petId)
          .order('spent_on', ascending: false)
          .order('created_at', ascending: false),
    );
    return rows.map(Expense.fromJson).toList();
  }

  Future<void> create(Expense expense) async {
    await _save(Change.put('expenses', expense.toInsertJson()));
  }

  Future<void> update(Expense expense) async {
    await _save(Change.update('expenses', expense.toInsertJson(), {'id': expense.id}));
  }

  Future<void> delete(String id) async {
    await _save(Change.delete('expenses', {'id': id}));
  }
}
