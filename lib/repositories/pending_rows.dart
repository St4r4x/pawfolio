import 'dart:math';

import '../date_only.dart';
import 'change.dart';
import 'offline_copies.dart';

/// Where each list the app loads comes from, by the first part of its name, and what it is
/// sorted by, the latest first.
const _lists = <String, ({String table, List<String> order})>{
  'pets': (table: 'pets', order: []),
  'vaccinations': (table: 'vaccinations', order: ['date_administered']),
  'treatments': (table: 'treatments', order: ['date_given']),
  'courses': (table: 'treatments', order: []),
  'vet_visits': (table: 'vet_visits', order: ['visit_date']),
  'weight_entries': (table: 'weight_entries', order: ['recorded_at']),
  'journal': (table: 'journal_entries', order: ['noted_on', 'noted_at']),
  'expenses': (table: 'expenses', order: ['spent_on', 'created_at']),
  'heats': (table: 'heats', order: ['started_on']),
  'rations': (table: 'rations', order: []),
  'care_routines': (table: 'care_routines', order: []),
  'food_bags': (table: 'food_bags', order: []),
  'moments': (table: 'moments', order: ['happened_at']),
};

/// The table that the rows of the list called [name] come from, or null for a list that is
/// worked out from others.
String? tableOf(String name) => _lists[name.split('/').first]?.table;

/// The list called [name], as it will be once the [pending] changes are made. The very same
/// [rows] when they change nothing. [copies] has the lists kept on the phone, by their names:
/// the reminders are worked out from the others.
Rows withPending(
  String name,
  Rows rows,
  List<Change> pending, {
  required Map<String, Rows> Function() copies,
  required DateTime now,
}) {
  if (pending.isEmpty) return rows;
  if (name == 'upcoming_reminders') return _dueWithPending(rows, pending, copies(), now);
  if (name == 'weighings') return _weighingsWithPending(rows, pending, copies(), now);

  final [list, ...rest] = name.split('/');
  final spec = _lists[list];
  if (spec == null) return rows;
  var result = rows;
  for (final change in pending) {
    if (change.table == spec.table ||
        (change.table == Change.dosesTable && spec.table == 'treatments')) {
      result = _made(change, result, petId: rest.firstOrNull);
    }
  }
  if (identical(result, rows)) return rows;
  if (list == 'courses') {
    final yesterday = dateOnly(DateTime(now.year, now.month, now.day - 1));
    result = [
      for (final row in result)
        if ((row['dose_times'] ?? row['spaced_times']) != null &&
            (row['last_day'] as String? ?? yesterday).compareTo(yesterday) >= 0)
          row,
    ];
  }
  return _sorted(result, spec.order);
}

/// What the database would say is due: for the pets whose records change, worked out again
/// from the copies of these.
Rows _dueWithPending(Rows rows, List<Change> pending, Map<String, Rows> copies, DateTime now) {
  var result = rows;
  for (final MapEntry(key: name, value: copy) in copies.entries) {
    final [list, ...rest] = name.split('/');
    final source = _sources[list];
    if (source == null || rest.isEmpty) continue;
    final records = withPending(name, copy, pending, copies: () => copies, now: now);
    if (identical(records, copy)) continue;
    result = [
      for (final row in result)
        if (row['pet_id'] != rest.first || row['source'] != source) row,
      ...dueRows(source, records, now: now),
    ];
  }
  return result;
}

const _sources = {
  'vaccinations': 'vaccination',
  'treatments': 'treatment',
  'vet_visits': 'vet_visit',
};

/// The pets to weigh, with the date of the last weighing.
Rows _weighingsWithPending(
  Rows rows,
  List<Change> pending,
  Map<String, Rows> copies,
  DateTime now,
) {
  final pets = copies['pets'];
  if (pets == null) return rows;
  Rows? made(String name) => switch (copies[name]) {
    final copy? => withPending(name, copy, pending, copies: () => copies, now: now),
    null => null,
  };
  final last = {for (final row in rows) row['id']: row['weight_entries']};
  return [
    for (final pet in made('pets')!)
      if (pet['weigh_every'] != null)
        {
          'id': pet['id'],
          'weigh_every': pet['weigh_every'],
          'weighing_from': pet['weighing_from'],
          'weight_entries': switch (made('weight_entries/${pet['id']}')) {
            [final latest, ...] => [
              {'recorded_at': latest['recorded_at']},
            ],
            [] => const <Object>[],
            null => last[pet['id']],
          },
        },
  ];
}

/// [petId] is whose list it is, null for everyone's.
Rows _made(Change change, Rows rows, {String? petId}) {
  final Change(:values, :match) = change;
  bool isIt(Map<String, dynamic> row) =>
      match.entries.every((field) => row[field.key] == field.value);

  switch (change.kind) {
    case ChangeKind.put:
      return _put(change, rows, petId);
    case ChangeKind.give:
      return _tick(change, rows, given: true);
    case ChangeKind.delete when change.table == Change.dosesTable:
      return _tick(change, rows, given: false);
    case ChangeKind.update || ChangeKind.delete when !rows.any(isIt):
      return rows;
    case ChangeKind.update:
      return [
        for (final row in rows) isIt(row) ? {...row, ...values} : row,
      ];
    case ChangeKind.delete:
      return [
        for (final row in rows)
          if (!isIt(row)) row,
      ];
    case ChangeKind.renew:
      // Already there: the server had heard, only its answer was lost.
      final added = rows.any((row) => row['id'] == values['id']) ? rows : _put(change, rows, petId);
      return identical(added, rows) && !rows.any((row) => row['id'] == change.previousId)
          ? rows
          : [
              for (final row in added)
                row['id'] == change.previousId
                    ? {...row, 'next_due_date': null, 'snoozed_until': null}
                    : row,
            ];
  }
}

Rows _put(Change change, Rows rows, String? petId) {
  final row = change.values;
  // A ration has no id of its own: a pet has one.
  final key = row.containsKey('id') ? 'id' : 'pet_id';
  final index = rows.indexWhere((other) => other[key] == row[key]);
  if (index >= 0) {
    return [...rows]..[index] = {...rows[index], ...row};
  }
  if (petId != null && row['pet_id'] != petId) return rows;
  return [
    {'created_at': change.at.toUtc().toIso8601String(), ...row},
    ...rows,
  ];
}

/// Ticks a dose of one of the treatments in [rows], or takes that back, and counts what is
/// left as the database does.
Rows _tick(Change change, Rows rows, {required bool given}) {
  final {'treatment_id': treatment, 'day': day, 'number': number} = change.match;
  final index = rows.indexWhere((row) => row['id'] == treatment);
  if (index < 0) return rows;
  final row = rows[index];
  final doses = (row['treatment_doses'] as List? ?? const []).cast<Map<String, dynamic>>();
  final by = change.match['given_by'];
  bool isIt(Map<String, dynamic> dose) =>
      dose['day'] == day && dose['number'] == number && (by == null || dose['given_by'] == by);
  if (doses.any(isIt) == given) return rows;
  final each = row['stock_per_dose'] as num? ?? 1;
  return [...rows]
    ..[index] = {
      ...row,
      'treatment_doses': [
        for (final dose in doses)
          if (!isIt(dose)) dose,
        if (given) {'day': day, 'number': number, ...change.values},
      ],
      if (row['stock'] case final num stock)
        'stock': given ? max(0, stock - each) : stock + each,
    };
}

/// The latest first, by the first of the [keys] that tells them apart. Without any, last.
Rows _sorted(Rows rows, List<String> keys) {
  if (keys.isEmpty) return rows;
  int compare(Map<String, dynamic> a, Map<String, dynamic> b) {
    for (final key in keys) {
      final order = switch ((a[key] as String?, b[key] as String?)) {
        (null, null) => 0,
        (null, _) => 1,
        (_, null) => -1,
        (final a?, final b?) => b.compareTo(a),
      };
      if (order != 0) return order;
    }
    return 0;
  }

  // Dart may swap two equal ones.
  final indexed = [...rows.indexed]
    ..sort((a, b) => switch (compare(a.$2, b.$2)) {
      0 => a.$1.compareTo(b.$1),
      final order => order,
    });
  return [for (final (_, row) in indexed) row];
}

/// What the `upcoming_reminders` view of the database says of the records of one pet, to be
/// kept in step with it. [source] is one of its sources.
Rows dueRows(String source, Rows records, {required DateTime now}) {
  if (source == 'vet_visit') {
    return [
      for (final visit in records)
        _dueRow(source, visit, label: visit['reason'], date: visit['visit_date'])
          ..['due_time'] = visit['visit_time'],
    ];
  }
  final doneOn = source == 'treatment' ? 'date_given' : 'date_administered';
  final today = dateOnly(now);
  String name(Map<String, dynamic> row) => (row['name'] as String).trim().toLowerCase();
  // Settled by a later one, once its day has come.
  bool isSettled(Map<String, dynamic> row) => records.any(
    (later) =>
        name(later) == name(row) &&
        (later[doneOn] as String).compareTo(row[doneOn] as String) > 0 &&
        (later[doneOn] as String).compareTo(today) <= 0,
  );
  return [
    for (final row in records)
      if (row['next_due_date'] case final String due when !isSettled(row))
        _dueRow(
          source,
          row,
          label: row['name'],
          date: switch (row['snoozed_until']) {
            final String snoozed when snoozed.compareTo(due) > 0 => snoozed,
            _ => due,
          },
        )..['amount'] = source == 'treatment' ? row['amount'] : null,
  ];
}

Map<String, dynamic> _dueRow(
  String source,
  Map<String, dynamic> record, {
  required Object? label,
  required Object? date,
}) => {
  'pet_id': record['pet_id'],
  'label': label,
  'due_date': date,
  'due_time': null,
  'source': source,
  'record_id': record['id'],
  'amount': null,
};
