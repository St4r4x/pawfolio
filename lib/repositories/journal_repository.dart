import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/journal_entry.dart';
import 'offline_copies.dart';

class JournalRepository {
  JournalRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
  final LoadRows _load;

  /// The most recent first. On the same day, those without a time come last.
  Future<List<JournalEntry>> fetchForPet(String petId) async {
    final rows = await _load(
      'journal/$petId',
      () => _client
          .from('journal_entries')
          .select()
          .eq('pet_id', petId)
          .order('noted_on', ascending: false)
          .order('noted_at', ascending: false),
    );
    return rows.map(JournalEntry.fromJson).toList();
  }

  Future<void> create(JournalEntry entry) async {
    await _client.from('journal_entries').upsert(entry.toInsertJson());
  }

  Future<void> update(JournalEntry entry) async {
    await _client.from('journal_entries').update(entry.toInsertJson()).eq('id', entry.id);
  }

  Future<void> delete(String id) async {
    await _client.from('journal_entries').delete().eq('id', id);
  }
}
