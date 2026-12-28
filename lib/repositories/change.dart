import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

enum ChangeKind { put, update, delete, give, renew }

/// Saves [change]. Returns the dose that was already there, for one that someone else had
/// ticked, and null otherwise.
typedef SaveChange = Future<Map<String, dynamic>?> Function(Change change);

/// Something to write in the database, put in a way that can be kept on the phone until
/// there is a connection.
///
/// Made twice, each comes to the same: when an answer is lost, nobody knows whether the
/// server heard. That is why the app chooses the ids, and why adding a box to what is left
/// of a treatment isn't one of these.
class Change {
  Change._(
    this.kind,
    this.table, {
    this.values = const {},
    this.match = const {},
    this.previousId,
    String? id,
    DateTime? at,
  }) : id = id ?? const Uuid().v4(),
       at = at ?? DateTime.now();

  /// Adds a record, or replaces it.
  Change.put(String table, Map<String, dynamic> row) : this._(ChangeKind.put, table, values: row);

  /// Changes [values], and nothing else, of the record that [match] is about.
  Change.update(String table, Map<String, dynamic> values, Map<String, dynamic> match)
    : this._(ChangeKind.update, table, values: values, match: match);

  Change.delete(String table, Map<String, dynamic> match)
    : this._(ChangeKind.delete, table, match: match);

  /// Ticks the dose that [key] is about, unless someone has. [tick] is who did and when, for
  /// one that isn't being ticked right now.
  Change.give(Map<String, dynamic> key, {Map<String, dynamic> tick = const {}})
    : this._(ChangeKind.give, dosesTable, values: tick, match: key);

  /// Adds a record that follows another one, whose reminder is settled.
  Change.renew(String table, String previousId, Map<String, dynamic> row)
    : this._(ChangeKind.renew, table, values: row, previousId: previousId);

  static const dosesTable = 'treatment_doses';

  final String id;
  final ChangeKind kind;
  final String table;
  final Map<String, dynamic> values;
  final Map<String, dynamic> match;
  final String? previousId;

  /// When it was noted.
  final DateTime at;

  /// The same, for later: the database says who ticks a dose and when, which has to be when
  /// it was given and not when the connection came back.
  Change signed(String userId) => kind != ChangeKind.give || values.isNotEmpty
      ? this
      : Change._(
          kind,
          table,
          values: {'given_by': userId, 'given_at': at.toUtc().toIso8601String()},
          match: match,
          id: id,
          at: at,
        );

  /// The same, for a dose that [userId] ticked and takes back before the server heard of
  /// either: someone else may have ticked it too, and that has to stay.
  Change onlyBy(String userId) => Change._(
    kind,
    table,
    values: values,
    match: {...match, 'given_by': userId},
    id: id,
    at: at,
  );

  /// Null for one from a later version of the app, which this one can't make.
  static Change? fromJson(Map<String, dynamic> json) {
    final kind = ChangeKind.values.asNameMap()[json['kind']];
    if (kind == null) return null;
    return Change._(
      kind,
      json['table'] as String,
      values: json['values'] as Map<String, dynamic>,
      match: json['match'] as Map<String, dynamic>,
      previousId: json['previous_id'] as String?,
      id: json['id'] as String,
      at: DateTime.parse(json['at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'table': table,
    'values': values,
    'match': match,
    'previous_id': previousId,
    'at': at.toIso8601String(),
  };
}

/// Makes changes on the server right away, or fails.
SaveChange saveOn(SupabaseClient client) =>
    (change) => sendChange(client, change);

/// Makes [change] on the server, see [SaveChange].
Future<Map<String, dynamic>?> sendChange(SupabaseClient client, Change change) async {
  final Change(:table, :values, :match) = change;
  switch (change.kind) {
    case ChangeKind.put:
      await client.from(table).upsert(values);
    case ChangeKind.update:
      await client.from(table).update(values).match(match.cast<String, Object>());
    case ChangeKind.delete:
      await client.from(table).delete().match(match.cast<String, Object>());
    case ChangeKind.renew:
      await client.rpc<void>(
        // renew_treatment, renew_vaccination
        'renew_${table.substring(0, table.length - 1)}',
        params: {'previous_id': change.previousId, 'renewed': values},
      );
    case ChangeKind.give:
      // Unless it is said, the database adds who and when.
      final added = await client
          .from(table)
          .upsert({...match, ...values}, ignoreDuplicates: true)
          .select('number');
      if (added.isNotEmpty) return null;
      return client
          .from(table)
          .select('given_by, given_at, sitter')
          .match(match.cast<String, Object>())
          .maybeSingle();
  }
  return null;
}
