import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:pawfolio/backup/backup.dart';
import 'package:pawfolio/backup/backup_archive.dart';
import 'package:pawfolio/backup/backup_place.dart';
import 'package:pawfolio/repositories/backup_repository.dart';

const me = '5f0c1a52-9d0e-4a5e-8a53-0d6f3f3f0001';
const partner = '5f0c1a52-9d0e-4a5e-8a53-0d6f3f3f0002';
const stranger = '5f0c1a52-9d0e-4a5e-8a53-0d6f3f3f0003';

/// Rex, who is the user's own, and Mia, who is their partner's.
Backup sampleBackup() => Backup(
  madeOn: DateTime(2026, 12, 20, 18, 30),
  files: {'rex': 'Rex/Photo.jpg', 'd1': 'Rex/Ordonnance.pdf'},
  tables: {
    'favorite_vets': [
      {'id': 'v2', 'owner_id': partner, 'place_id': 'osm/1', 'name': 'Clinique du Parc', 'is_main': true},
      {'id': 'v3', 'owner_id': partner, 'place_id': 'osm/2', 'name': 'Clinique du Port', 'is_main': false},
      {'id': 'v1', 'owner_id': me, 'place_id': 'osm/1', 'name': 'Clinique du Parc', 'is_main': true},
    ],
    'pets': [
      {'id': 'rex', 'owner_id': me, 'name': 'Rex', 'species': 'dog', 'photo_url': 'http://x/pet-photos/$me/1.jpg'},
      {'id': 'mia', 'owner_id': partner, 'name': 'Mia', 'species': 'cat', 'photo_url': null},
    ],
    'rations': [
      {'pet_id': 'rex', 'food': 'dry', 'meals': 2},
    ],
    'treatments': [
      {'id': 't1', 'pet_id': 'rex', 'name': 'Apoquel', 'stock': 10, 'stock_per_dose': 0.5},
    ],
    'treatment_doses': [
      {'treatment_id': 't1', 'day': '2026-12-19', 'number': 0, 'given_by': me},
      {'treatment_id': 't1', 'day': '2026-12-19', 'number': 1, 'given_by': partner},
      {'treatment_id': 't1', 'day': '2026-12-20', 'number': 0, 'given_by': null},
    ],
    'vaccinations': [
      {'id': 'c1', 'pet_id': 'rex', 'name': 'Rage', 'vet_id': 'v2'},
    ],
    'vet_visits': [
      {'id': 'r1', 'pet_id': 'rex', 'reason': 'Bilan', 'vet_id': 'v1'},
    ],
    'weight_entries': [],
    'journal_entries': [],
    'expenses': [],
    'heats': [],
    'care_routines': [],
    'food_bags': [],
    'documents': [
      {
        'id': 'd1',
        'pet_id': 'rex',
        'source': 'vet_visit',
        'record_id': 'r1',
        'name': 'Ordonnance',
        'path': '$me/rex/a.pdf',
        'mime_type': 'application/pdf',
        'created_at': '2026-12-01T10:00:00+00:00',
      },
    ],
  },
);

/// [backup] as the file that was made of it.
Future<Uint8List> zipOf(Backup backup) async {
  final output = OutputMemoryStream();
  final writer = BackupWriter(output, madeOn: backup.madeOn);
  for (final name in backup.files.values) {
    writer.add(name, utf8.encode('contenu de $name'));
  }
  await writer.finish(backup);
  return output.getBytes();
}

/// Where the user says to put a backup, and which one they choose.
class FakeBackupPlace implements BackupPlace {
  OutputMemoryStream? written;

  /// Under what name each was handed over.
  final handedOver = <String>[];

  /// Whether the user goes through with it.
  bool accepts = true;
  Uint8List? chosen;
  int cleared = 0;

  @override
  Future<OutputStream> create() async => written = OutputMemoryStream();

  @override
  Future<bool> handOver(String name) async {
    if (accepts) handedOver.add(name);
    return accepts;
  }

  @override
  Future<InputStream?> pick() async => switch (chosen) {
    final bytes? => InputMemoryStream(bytes),
    null => null,
  };

  @override
  Future<void> clear() async => cleared++;
}

/// An account of which [current] is what is there.
class FakeBackups implements BackupRepository {
  Backup current = sampleBackup();
  Object? failure;

  /// Set to look at what is on screen in the meantime.
  Future<void>? delay;
  int lost = 0;

  /// Rex is deleted, and with him all that was noted: Mia has nothing.
  void loseRex() {
    current['pets'].removeWhere((pet) => pet['id'] == 'rex');
    for (final MapEntry(key: table, value: rows) in current.tables.entries) {
      if (!const {'pets', 'favorite_vets'}.contains(table)) rows.clear();
    }
  }

  final restored = <String>[];

  @override
  Future<int> save(
    BackupWriter writer, {
    required DateTime now,
    required OnProgress onProgress,
  }) async {
    onProgress(1, 3);
    await delay;
    if (failure case final failure?) throw failure;
    await writer.finish(Backup(madeOn: now, tables: current.tables));
    return lost;
  }

  @override
  Future<Restoration> compare(Backup backup) async =>
      Restoration.plan(backup, current: current, userId: me, people: {me, partner});

  @override
  Future<void> restore(
    Restoration restoration,
    Iterable<PetToRestore> pets,
    BackupReader reader, {
    required OnProgress onProgress,
  }) async {
    onProgress(1, 2);
    await delay;
    if (failure case final failure?) throw failure;
    restored.addAll(pets.map((pet) => pet.name));
  }
}
