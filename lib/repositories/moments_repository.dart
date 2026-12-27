import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/moment.dart';
import '../moments.dart';
import 'change.dart';
import 'offline_copies.dart';

class MomentsRepository {
  MomentsRepository(this._client, {this._load = loadFromServer, SaveChange? save})
    : _save = save ?? saveOn(_client);

  final SupabaseClient _client;
  final LoadRows _load;
  final SaveChange _save;

  static const _table = 'moments';

  /// Those of every pet in the last [momentDays], the latest first.
  Future<List<Moment>> fetchLatest({required DateTime now}) async {
    final from = DateTime(now.year, now.month, now.day - momentDays + 1);
    final rows = await _load(
      _table,
      () => _client
          .from(_table)
          .select()
          .gte('happened_at', from.toUtc().toIso8601String())
          .order('happened_at', ascending: false),
    );
    return [
      for (final row in rows)
        // A copy kept on the phone may be from last week.
        if (Moment.fromJson(row) case final moment? when !moment.at.isBefore(from)) moment,
    ];
  }

  Future<void> create(Moment moment) async {
    await _save(Change.put(_table, moment.toJson()));
  }

  Future<void> update(Moment moment) async {
    await _save(Change.update(_table, moment.toJson(), {'id': moment.id}));
  }

  Future<void> delete(String id) async {
    await _save(Change.delete(_table, {'id': id}));
  }
}
