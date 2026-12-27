import 'package:supabase_flutter/supabase_flutter.dart';

import '../date_only.dart';
import '../models/care_routine.dart';
import 'change.dart';
import 'offline_copies.dart';

/// Who did something last, and when.
typedef LastTime = ({DateTime? on, String? by});

class CareRoutinesRepository {
  CareRoutinesRepository(this._client, {this._load = loadFromServer, SaveChange? save})
    : _save = save ?? saveOn(_client);

  final SupabaseClient _client;
  final LoadRows _load;
  final SaveChange _save;

  static const _table = 'care_routines';

  /// Those of every pet, the oldest first. The reminders need them all at once.
  static Future<List<CareRoutine>> fetchAllFrom(SupabaseClient client, LoadRows load) async {
    final rows = await load(
      _table,
      () => client.from(_table).select().order('created_at', ascending: true),
    );
    return rows.map(CareRoutine.fromJson).toList();
  }

  Future<List<CareRoutine>> fetchAll() => fetchAllFrom(_client, _load);

  Future<void> create(CareRoutine routine) async {
    await _save(Change.put(_table, routine.toJson()));
  }

  Future<void> update(CareRoutine routine) async {
    await _save(Change.update(_table, routine.toJson(), {'id': routine.id}));
  }

  /// Notes when it was done last, and nothing else.
  Future<void> setLastTime(String id, LastTime last) async {
    await _save(
      Change.update(
        _table,
        {'done_on': last.on == null ? null : dateOnly(last.on!), 'done_by': last.by},
        {'id': id},
      ),
    );
  }

  Future<void> postpone(String id, DateTime until) async {
    await _save(Change.update(_table, {'due_from': dateOnly(until)}, {'id': id}));
  }

  Future<void> delete(String id) async {
    await _save(Change.delete(_table, {'id': id}));
  }
}
