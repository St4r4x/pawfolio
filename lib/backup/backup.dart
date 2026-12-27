import 'dart:math';

import 'package:uuid/uuid.dart';

import '../formatting.dart';
import '../repositories/change.dart' show Change;
import '../repositories/offline_copies.dart' show Rows;

/// Every table a backup holds, with what tells its rows apart. Each comes after those its
/// rows belong to. Not the meals and walks: they are forgotten after a week.
const backupTables = {
  'favorite_vets': ['id'],
  'pets': ['id'],
  'rations': ['pet_id'],
  'treatments': ['id'],
  Change.dosesTable: ['treatment_id', 'day', 'number'],
  'vaccinations': ['id'],
  'vet_visits': ['id'],
  'weight_entries': ['id'],
  'journal_entries': ['id'],
  'expenses': ['id'],
  'heats': ['id'],
  'care_routines': ['id'],
  'food_bags': ['pet_id'],
  'documents': ['id'],
};

/// Everything there is in an account, as the database has it: what a later version of the
/// app adds comes along by itself.
class Backup {
  const Backup({required this.madeOn, required this.tables, this.files = const {}});

  final DateTime madeOn;
  final Map<String, Rows> tables;

  /// Where each photo and document is in the backup, by the id of the pet or of the document.
  final Map<String, String> files;

  Rows operator [](String table) => tables[table] ?? const [];

  /// To be raised when an older version could no longer make sense of a backup.
  static const _format = 1;

  factory Backup.fromJson(Object? json) {
    try {
      final backup = json as Map<String, dynamic>;
      if (backup['format'] as int > _format) {
        throw const RejectedBackup(
          "Cette sauvegarde vient d'une version plus récente de Pawfolio. Mets l'appli à jour, "
          'puis réessaie.',
        );
      }
      final tables = backup['tables'] as Map<String, dynamic>;
      return Backup(
        madeOn: DateTime.parse(backup['made_on'] as String).toLocal(),
        tables: {
          for (final table in backupTables.keys)
            table: [
              for (final row in tables[table] as List? ?? const []) row as Map<String, dynamic>,
            ],
        },
        files: (backup['files'] as Map).cast<String, String>(),
      );
    } on RejectedBackup {
      rethrow;
    } catch (_) {
      throw const RejectedBackup.unreadable();
    }
  }

  Map<String, dynamic> toJson() => {
    'format': _format,
    'made_on': madeOn.toUtc().toIso8601String(),
    'tables': tables,
    'files': files,
  };

  static String nameFor(DateTime day) => 'Pawfolio, sauvegarde du ${fullDate(day)}.zip';
}

/// Why a backup can't be made or put back, in words meant for the user.
class RejectedBackup implements Exception {
  const RejectedBackup(this.message);

  const RejectedBackup.unreadable() : message = "Ce fichier n'est pas une sauvegarde de Pawfolio.";

  const RejectedBackup.damaged()
    : message = 'Cette sauvegarde est abîmée. Essaie avec une autre copie du fichier.';

  final String message;
}

/// What a backup has and an account doesn't, ready to be added to it. Nothing that is there
/// is changed, and nothing is added twice: when it stops halfway, doing it again is enough.
class Restoration {
  const Restoration(this.vets, this.pets);

  /// [current] is everything there is now in the account of [userId], who shares it with
  /// [people].
  factory Restoration.plan(
    Backup backup, {
    required Backup current,
    required String userId,
    Set<String> people = const {},
  }) => _Plan(backup, current, userId, {...people, userId}).restoration;

  /// The favorite vets to add. The records say who they are with.
  final Rows vets;

  /// Every pet of the backup, complete or not.
  final List<PetToRestore> pets;

  bool get isEmpty => vets.isEmpty && pets.every((pet) => pet.isComplete);
}

class _Plan {
  _Plan(this.backup, this.current, this.userId, this.people);

  final Backup backup;
  final Backup current;
  final String userId;
  final Set<String> people;

  late final _there = {
    for (final table in backupTables.keys)
      table: {for (final row in current[table]) _keyOf(table, row)},
  };

  static String _keyOf(String table, Map<String, dynamic> row) =>
      [for (final column in backupTables[table]!) row[column]].join(' ');

  bool _isMissing(String table, Map<String, dynamic> row) =>
      !_there[table]!.contains(_keyOf(table, row));

  /// The id of a copy, always the same for the same user: done again, it finds what it has
  /// added.
  String _copyOf(String id) => const Uuid().v5(userId, id);

  late final _petOfTreatment = {
    for (final row in backup['treatments']) row['id']: row['pet_id'],
  };

  /// Which vet of the account each one of the backup is.
  final _vets = <Object?, String>{};

  Restoration get restoration {
    final vets = _missingVets();
    return Restoration(vets, [for (final pet in backup['pets']) _petToRestore(pet)]);
  }

  Rows _missingVets() {
    final idAt = {
      for (final vet in current['favorite_vets']) vet['place_id'] as String: vet['id'] as String,
    };
    final hasMain = current['favorite_vets'].any((vet) => vet['is_main'] == true);
    final missing = <Map<String, dynamic>>[];
    bool isMine(Map<String, dynamic> vet) => vet['owner_id'] == userId;
    // Two people of a household may each have added the same clinic.
    for (final vet in [
      ...backup['favorite_vets'].where(isMine),
      ...backup['favorite_vets'].where((vet) => !isMine(vet)),
    ]) {
      final id = vet['id'] as String;
      if (!_isMissing('favorite_vets', vet)) {
        _vets[id] = id;
        continue;
      }
      _vets[id] = idAt.putIfAbsent(vet['place_id'] as String, () {
        final newId = isMine(vet) ? id : _copyOf(id);
        missing.add({
          ...vet,
          'id': newId,
          'owner_id': userId,
          'is_main': vet['is_main'] == true && !hasMain,
        });
        return newId;
      });
    }
    return missing;
  }

  PetToRestore _petToRestore(Map<String, dynamic> pet) {
    // Someone else's, whom the user no longer shares it with, may still be in the database
    // under that id.
    final isCopy = pet['owner_id'] != userId && _isMissing('pets', pet);
    String idOf(Object? id) => isCopy ? _copyOf(id! as String) : id! as String;

    final id = idOf(pet['id']);
    final now = current['pets'].where((row) => row['id'] == id).firstOrNull;
    Map<String, dynamic> moved(Map<String, dynamic> row) => {
      ...row,
      if (row.containsKey('id')) 'id': idOf(row['id']),
      'pet_id': id,
      if (row.containsKey('vet_id')) 'vet_id': _vets[row['vet_id']],
      if (row['record_id'] case final record?) 'record_id': idOf(record),
      // Those that share its food come from the same place as it does.
      if (row['others'] case final List<dynamic> others) 'others': [...others.map(idOf)],
      // The database refuses someone it doesn't know, or no longer does.
      if (row.containsKey('done_by') && !people.contains(row['done_by'])) 'done_by': null,
    };
    Map<String, dynamic> movedTick(Map<String, dynamic> tick) => {
      ...tick,
      'treatment_id': idOf(tick['treatment_id']),
      if (!people.contains(tick['given_by'])) 'given_by': null,
    };

    Rows missing(String table) => [
      for (final row in backup[table])
        if (row['pet_id'] == pet['id'])
          if (moved(row) case final row when _isMissing(table, row)) row,
    ];
    return PetToRestore(
      id: id,
      name: pet['name'] as String,
      species: pet['species'] as String,
      ownerId: now?['owner_id'] as String? ?? userId,
      row: now == null ? {...pet, 'id': id, 'owner_id': userId, 'photo_url': null} : null,
      photo: now == null ? backup.files[pet['id']] : null,
      records: {
        for (final table in backupTables.keys)
          if (!const {'favorite_vets', 'pets', 'documents'}.contains(table))
            table: table == Change.dosesTable
                ? [
                    for (final tick in backup[table])
                      if (_petOfTreatment[tick['treatment_id']] == pet['id'])
                        if (movedTick(tick) case final tick when _isMissing(table, tick)) tick,
                  ]
                : missing(table),
      },
      documents: [
        for (final row in backup['documents'])
          if (row['pet_id'] == pet['id'])
            // Without its file, there would be nothing to open.
            if (backup.files[row['id']] case final file?)
              if (moved(row) case final row when _isMissing('documents', row))
                (file: file, row: row),
      ],
    );
  }
}

/// A document to send again, and where its file is in the backup.
typedef DocumentToRestore = ({String file, Map<String, dynamic> row});

/// What a pet of the backup is missing.
class PetToRestore {
  const PetToRestore({
    required this.id,
    required this.name,
    required this.species,
    required this.ownerId,
    required this.row,
    required this.photo,
    required this.records,
    required this.documents,
  });

  final String id;
  final String name;
  final String species;

  /// In whose folder its files go.
  final String ownerId;

  /// The pet itself, or null when it is there.
  final Map<String, dynamic>? row;

  /// Where its photo is in the backup.
  final String? photo;

  /// Its records, by table.
  final Map<String, Rows> records;
  final List<DocumentToRestore> documents;

  bool get isNew => row != null;

  /// How many records and documents there are to add. Not the ticks: there is one for each
  /// tablet that was ever given.
  int get count => documents.length + [
    for (final MapEntry(key: table, value: rows) in records.entries)
      if (table != Change.dosesTable) rows.length,
  ].fold(0, (sum, count) => sum + count);

  bool get isComplete =>
      !isNew && documents.isEmpty && records.values.every((rows) => rows.isEmpty);

  /// The treatments to add, with what was left before all their ticks: the database takes each
  /// one off the box as it is added.
  Rows get treatmentsBeforeTicks => [
    for (final row in records['treatments']!)
      if (row['stock'] case final num stock)
        {...row, 'stock': min(stock + _ticksOf(row) * (row['stock_per_dose'] as num), _mostStock)}
      else
        row,
  ];

  /// What is really left of those that have ticks, once they are added. The same, but for a
  /// treatment that has gone on for years: the database only counts so far.
  Map<String, num> get stocks => {
    for (final row in records['treatments']!)
      if (row['stock'] case final num stock when _ticksOf(row) > 0) row['id'] as String: stock,
  };

  int _ticksOf(Map<String, dynamic> treatment) => records[Change.dosesTable]!
      .where((tick) => tick['treatment_id'] == treatment['id'])
      .length;

  static const _mostStock = 9999.99;
}
