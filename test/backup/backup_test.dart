import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/backup/backup.dart';
import 'package:pawfolio/repositories/offline_copies.dart' show Rows;

import '../fake_backup.dart';

void main() {
  Restoration plan(
    Backup backup, {
    Map<String, Rows> current = const {},
    String userId = me,
    Set<String> people = const {},
  }) => Restoration.plan(
    backup,
    current: Backup(madeOn: backup.madeOn, tables: current),
    userId: userId,
    people: people,
  );

  test('nothing is missing from the account it was just made of', () {
    final backup = sampleBackup();
    final restoration = plan(backup, current: backup.tables, people: {me, partner});
    expect(restoration.isEmpty, isTrue);
    expect(restoration.pets.map((pet) => pet.isComplete), everyElement(isTrue));
  });

  test('a deleted pet comes back as it was, with all it had', () {
    final backup = sampleBackup();
    final restoration = plan(
      backup,
      current: {'favorite_vets': backup['favorite_vets']},
      people: {me, partner},
    );
    final rex = restoration.pets.first;

    expect(restoration.vets, isEmpty);
    expect(rex.isNew, isTrue);
    // Its photo went away with it: the address is of no use.
    expect(rex.row, {...backup['pets'].first, 'photo_url': null});
    expect(rex.photo, 'Rex/Photo.jpg');
    expect(rex.records['vaccinations'], backup['vaccinations']);
    expect(rex.records['vet_visits'], backup['vet_visits']);
    expect(rex.records['treatments'], backup['treatments']);
    expect(rex.records['treatment_doses'], backup['treatment_doses']);
    expect(rex.records['rations'], backup['rations']);
    expect(rex.documents.single.file, 'Rex/Ordonnance.pdf');
    expect(rex.documents.single.row, backup['documents'].single);
    // The treatment, the vaccine, the visit, the ration and the document. Not the three ticks.
    expect(rex.count, 5);
  });

  test('only adds what is missing to a pet that is still there', () {
    final backup = sampleBackup();
    final restoration = plan(
      backup,
      current: {
        ...backup.tables,
        // Renamed since: nothing takes that back.
        'pets': [
          for (final pet in backup['pets']) {...pet, 'name': 'Rexou'},
        ],
        'vet_visits': [],
        'treatment_doses': [backup['treatment_doses'].first],
      },
      people: {me, partner},
    );
    final rex = restoration.pets.first;
    expect(rex.isNew, isFalse);
    expect(rex.photo, isNull);
    expect(rex.records['vet_visits'], backup['vet_visits']);
    expect(rex.records['treatment_doses'], hasLength(2));
    expect(rex.records['treatments'], isEmpty);
    expect(rex.count, 1);
    expect(restoration.pets.last.isComplete, isTrue);
  });

  test('a routine keeps who did it last only when the server knows them', () {
    final backup = sampleBackup();
    final nails = {
      'id': 'c1',
      'pet_id': 'rex',
      'kind': 'nails',
      'done_on': '2026-12-20',
      'done_by': partner,
    };
    backup.tables['care_routines'] = [nails];
    Map<String, dynamic> restored(Set<String> people) =>
        plan(backup, people: people).pets.first.records['care_routines']!.single;
    expect(restored({me, partner})['done_by'], partner);
    expect(restored({me})['done_by'], isNull);
    expect(restored({me})['done_on'], '2026-12-20');
  });

  test('a bag of food is still for the same pets in another account', () {
    final backup = sampleBackup();
    backup.tables['food_bags'] = [
      {'pet_id': 'rex', 'others': ['mia'], 'bag_grams': 12000},
    ];
    final [rex, mia] = plan(backup, userId: stranger).pets;
    expect(rex.records['food_bags']!.single, {
      'pet_id': rex.id,
      'others': [mia.id],
      'bag_grams': 12000,
    });
    // Nothing changes in the one it was made from.
    expect(plan(backup).pets.first.records['food_bags']!.single['others'], ['mia']);
  });

  group('in another account', () {
    final backup = sampleBackup();
    final restoration = plan(backup, userId: stranger);
    final rex = restoration.pets.first;

    test('everything gets a new id, and still belongs together', () {
      expect(rex.id, isNot('rex'));
      expect(rex.row!['id'], rex.id);
      expect(rex.row!['owner_id'], stranger);
      expect(rex.ownerId, stranger);

      final treatment = rex.records['treatments']!.single;
      expect(treatment['id'], isNot('t1'));
      expect(treatment['pet_id'], rex.id);
      expect(
        rex.records['treatment_doses']!.map((tick) => tick['treatment_id']).toSet(),
        {treatment['id']},
      );
      expect(rex.records['rations']!.single['pet_id'], rex.id);

      final visit = rex.records['vet_visits']!.single;
      final document = rex.documents.single.row;
      expect(document['pet_id'], rex.id);
      expect(document['record_id'], visit['id']);
      expect(document['source'], 'vet_visit');

      expect(restoration.vets.map((vet) => vet['owner_id']).toSet(), {stranger});
      expect(visit['vet_id'], restoration.vets.first['id']);
    });

    test('nobody is said to have given a dose whom the server may not know', () {
      expect(rex.records['treatment_doses']!.map((tick) => tick['given_by']), everyElement(isNull));
    });

    test('doing it again adds nothing', () {
      final now = {
        'favorite_vets': restoration.vets,
        'pets': [for (final pet in restoration.pets) pet.row!],
        for (final table in rex.records.keys)
          table: [for (final pet in restoration.pets) ...pet.records[table]!],
        'documents': [
          for (final pet in restoration.pets)
            for (final document in pet.documents) document.row,
        ],
      };
      expect(plan(backup, current: now, userId: stranger).isEmpty, isTrue);
    });
  });

  test("someone else's pet comes back as the user's own once it is out of reach", () {
    final backup = sampleBackup();
    final mia = plan(backup).pets.last;
    expect(mia.isNew, isTrue);
    expect(mia.id, isNot('mia'));
    expect(mia.row!['owner_id'], me);

    // Still shared: it is there.
    expect(plan(backup, current: backup.tables, people: {me, partner}).pets.last.id, 'mia');
  });

  group('vets', () {
    test('a clinic that both had added comes back once', () {
      final vets = plan(sampleBackup()).vets;
      expect(vets.map((vet) => vet['place_id']), ['osm/1', 'osm/2']);
      expect(vets.map((vet) => vet['owner_id']).toSet(), {me});
      // The user's own copy keeps its id.
      expect(vets.first['id'], 'v1');
      expect(vets.map((vet) => vet['is_main']), [true, false]);
    });

    test('records go with the one that is there, whatever its id', () {
      final restoration = plan(
        sampleBackup(),
        current: {
          'favorite_vets': [
            {'id': 'other', 'owner_id': partner, 'place_id': 'osm/1', 'is_main': false},
            {'id': 'main', 'owner_id': me, 'place_id': 'osm/9', 'is_main': true},
          ],
        },
      );
      // There is one main vet, and there is one already.
      expect(restoration.vets.single['place_id'], 'osm/2');
      final backed = restoration.pets.first.records;
      expect(backed['vet_visits']!.single['vet_id'], 'other');
      expect(backed['vaccinations']!.single['vet_id'], 'other');
    });

    test('a record that was with none stays that way', () {
      final backup = sampleBackup();
      backup['vet_visits'].single['vet_id'] = null;
      expect(plan(backup).pets.first.records['vet_visits']!.single['vet_id'], isNull);
    });
  });

  group('what is left of a box', () {
    test('counts the ticks that the database takes off it', () {
      final rex = plan(sampleBackup()).pets.first;
      // 10 left, and three doses of half a tablet.
      expect(rex.treatmentsBeforeTicks.single['stock'], 11.5);
      expect(rex.stocks, {'t1': 10});
    });

    test('never asks for more than the database can hold', () {
      final backup = sampleBackup();
      backup['treatments'].single.addAll({'stock': 9999, 'stock_per_dose': 50});
      final rex = plan(backup).pets.first;
      expect(rex.treatmentsBeforeTicks.single['stock'], 9999.99);
      expect(rex.stocks, {'t1': 9999});
    });

    test('is left alone when nobody counts them', () {
      final backup = sampleBackup();
      backup['treatments'].single['stock'] = null;
      final rex = plan(backup).pets.first;
      expect(rex.treatmentsBeforeTicks, backup['treatments']);
      expect(rex.stocks, isEmpty);
    });
  });

  test('a document whose file was already lost is left out', () {
    final backup = sampleBackup();
    final without = Backup(madeOn: backup.madeOn, tables: backup.tables);
    final rex = plan(without).pets.first;
    expect(rex.documents, isEmpty);
    expect(rex.photo, isNull);
  });

  group('the file', () {
    test('says everything there was', () {
      final backup = sampleBackup();
      final read = Backup.fromJson(jsonDecode(jsonEncode(backup)));
      expect(read.madeOn, backup.madeOn);
      expect(read.files, backup.files);
      for (final table in backupTables.keys) {
        expect(read[table], backup[table], reason: table);
      }
    });

    test('of a later version asks for an update', () {
      final later = {...sampleBackup().toJson(), 'format': 2};
      expect(
        () => Backup.fromJson(later),
        throwsA(isA<RejectedBackup>().having((e) => e.message, 'message', contains('à jour'))),
      );
    });

    test('that is about something else is told apart', () {
      for (final other in [null, <dynamic>[], <String, dynamic>{}, {'format': 'x'}, 3]) {
        expect(
          () => Backup.fromJson(other),
          throwsA(isA<RejectedBackup>().having((e) => e.message, 'message', contains("n'est pas"))),
          reason: '$other',
        );
      }
    });
  });
}
