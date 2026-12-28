import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:pawfolio/backup/backup.dart';
import 'package:pawfolio/backup/backup_archive.dart';
import 'package:pawfolio/repositories/backup_repository.dart';
import 'package:pawfolio/repositories/documents_repository.dart';
import 'package:pawfolio/repositories/kept_files.dart';
import 'package:pawfolio/repositories/offline_copies.dart' show Rows;
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../fake_backup.dart';
import '../fake_videos.dart';

/// Keeps nothing.
class _NoFiles extends Fake implements KeptFiles {
  @override
  Future<Uint8List?> read(String path) async => null;

  @override
  Future<void> write(String path, Uint8List bytes) async {}
}

void main() {
  /// What the server has, by table.
  late Map<String, Rows> tables;

  /// The files the server has.
  late Set<String> files;

  /// What was asked of the server, other than to read: "POST vet_visits".
  late List<String> writes;
  late FakeVideos videos;
  late List<Request> requests;

  setUp(() {
    tables = {
      for (final MapEntry(:key, :value) in sampleBackup().tables.entries) key: [...value],
    };
    files = {'pet-photos/$me/1.jpg', 'pet-documents/$me/rex/a.pdf'};
    writes = [];
    videos = FakeVideos();
    requests = [];
  });

  Future<Response> answer(Request request) async {
    requests.add(request);
    final [kind, _, ...rest] = request.url.pathSegments;
    if (kind == 'storage') {
      final path = rest.skip(1).join('/');
      if (request.method == 'GET') {
        return files.contains(path)
            ? Response.bytes(utf8.encode('fichier $path'), 200)
            : Response('{"statusCode":"404","error":"not_found","message":"Object not found"}', 400);
      }
      writes.add('fichier $path');
      return Response('{"Key":"$path"}', 200);
    }
    if (request.method != 'GET') {
      writes.add('${request.method} ${rest.last}');
      return Response('', 201, request: request);
    }
    final from = int.parse(request.url.queryParameters['offset']!);
    final rows = tables[rest.last]!
        .skip(from)
        .take(int.parse(request.url.queryParameters['limit']!));
    return Response.bytes(
      utf8.encode(jsonEncode(rows.toList())),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
      request: request,
    );
  }

  BackupRepository repository() {
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) => answer(request)),
    );
    return BackupRepository(client, DocumentsRepository(client, _NoFiles()), videos);
  }

  Future<(BackupReader, int, List<String>)> save() async {
    final output = OutputMemoryStream();
    final progress = <String>[];
    final now = DateTime(2026, 12, 20);
    final lost = await repository().save(
      BackupWriter(output, madeOn: now),
      now: now,
      onProgress: (done, total) => progress.add('$done/$total'),
    );
    return (BackupReader(InputMemoryStream(output.getBytes())), lost, progress);
  }

  group('saving', () {
    test('takes every table, with the photos and the documents', () async {
      final (reader, lost, progress) = await save();
      expect(lost, 0);
      expect(progress, ['0/2', '1/2', '2/2']);
      for (final table in backupTables.keys) {
        expect(reader.backup[table], tables[table], reason: table);
      }
      expect(reader.backup.files, {'rex': 'Rex/Photo.jpg', 'd1': 'Rex/Ordonnance.pdf'});
      expect(utf8.decode(reader.read('Rex/Photo.jpg')), 'fichier pet-photos/$me/1.jpg');
      expect(utf8.decode(reader.read('Rex/Ordonnance.pdf')), 'fichier pet-documents/$me/rex/a.pdf');
    });

    test('reads long tables to the end, in an order that holds', () async {
      tables['treatment_doses'] = [
        for (var day = 0; day < 1200; day++)
          {'treatment_id': 't1', 'day': '$day', 'number': 0, 'given_by': null},
      ];
      final (reader, _, _) = await save();
      expect(reader.backup['treatment_doses'], tables['treatment_doses']);
      final asked = requests.where((request) => request.url.path.endsWith('treatment_doses'));
      expect(asked.map((request) => request.url.queryParameters['offset']), ['0', '500', '1000']);
      expect(
        asked.first.url.queryParameters['order'],
        'treatment_id.asc.nullslast,day.asc.nullslast,number.asc.nullslast',
      );
    });

    test('does without a file the server has lost', () async {
      files.remove('pet-documents/$me/rex/a.pdf');
      final (reader, lost, _) = await save();
      expect(lost, 1);
      expect(reader.backup.files.keys, ['rex']);
      expect(reader.backup['documents'], hasLength(1));
    });

    test('gives each file a name of its own, in the folder of its pet', () async {
      tables['pets']!.last['name'] = 'rex';
      tables['documents'] = [
        for (final (index, (pet, name)) in [
          ('rex', 'Ordonnance'),
          ('rex', 'ordonnance'),
          ('rex', 'Analyses 12/03 : sang'),
          ('mia', 'Ordonnance.pdf'),
        ].indexed)
          {...tables['documents']!.first, 'id': 'd$index', 'pet_id': pet, 'name': name},
      ];
      final (reader, _, _) = await save();
      expect(reader.backup.files, {
        'rex': 'Rex/Photo.jpg',
        'd0': 'Rex/Ordonnance.pdf',
        'd1': 'Rex/ordonnance (2).pdf',
        'd2': 'Rex/Analyses 12-03 - sang.pdf',
        'd3': 'rex (2)/Ordonnance.pdf',
      });
    });
  });

  group('restoring', () {
    Future<List<String>> restore(Map<String, Rows> current, {Rows? documents}) async {
      final sample = sampleBackup();
      final backup = Backup(
        madeOn: sample.madeOn,
        tables: {...sample.tables, 'documents': ?documents},
        files: sample.files,
      );
      final reader = BackupReader(InputMemoryStream(await zipOf(backup)));
      final restoration = Restoration.plan(
        backup,
        current: Backup(madeOn: backup.madeOn, tables: current),
        userId: me,
      );
      final progress = <String>[];
      await repository().restore(
        restoration,
        restoration.pets.where((pet) => pet.name == 'Rex'),
        reader,
        onProgress: (done, total) => progress.add('$done/$total'),
      );
      return progress;
    }

    Map<String, dynamic> sent(String table) =>
        (jsonDecode(requests.firstWhere((r) => r.url.path.endsWith('/$table')).body) as List).first
            as Map<String, dynamic>;

    test('adds each thing after what it belongs to, and the file of a document first', () async {
      expect(await restore({}), ['0/2', '1/2', '2/2']);
      expect(writes, [
        'POST favorite_vets',
        'fichier pet-photos/$me/rex.jpg',
        'POST pets',
        'POST rations',
        'POST treatments',
        'POST treatment_doses',
        'POST vaccinations',
        'POST vet_visits',
        'PATCH treatments',
        'fichier pet-documents/$me/rex/d1.pdf',
        'POST documents',
      ]);
      expect(sent('pets')['photo_url'], endsWith('/pet-photos/$me/rex.jpg'));
      expect(sent('documents')['path'], '$me/rex/d1.pdf');
      // Before the ticks, then what is really left.
      expect(sent('treatments')['stock'], 11.5);
      final patch = requests.firstWhere((request) => request.method == 'PATCH');
      expect(jsonDecode(patch.body), {'stock': 10});
      expect(patch.url.queryParameters, {'id': 'eq.t1'});
    });

    test('draws a video again, whose picture is not in the backup', () async {
      final documents = sampleBackup().tables['documents']!;
      documents.single
        ..['path'] = '$me/rex/a.mp4'
        ..['mime_type'] = 'video/mp4';
      List<String> files() => writes.where((write) => write.contains('pet-documents')).toList();

      await restore({}, documents: documents);
      expect(files(), [
        'fichier pet-documents/$me/rex/d1.mp4',
        'fichier pet-documents/$me/rex/d1.jpg',
      ]);

      // It does without.
      writes.clear();
      videos.pictureFailure = StateError('no picture');
      await restore({}, documents: documents);
      expect(files(), ['fichier pet-documents/$me/rex/d1.mp4']);
      expect(writes.last, 'POST documents');
    });

    test('never writes over what is there by now', () async {
      await restore({});
      final posts = requests.where((r) => r.method == 'POST' && r.url.path.startsWith('/rest'));
      for (final request in posts) {
        expect(request.headers['prefer'], contains('resolution=ignore-duplicates'));
      }
      final doses = posts.firstWhere((r) => r.url.path.endsWith('treatment_doses'));
      expect(doses.url.queryParameters['on_conflict'], 'treatment_id,day,number');
    });

    test('says nothing to the server about what is not missing', () async {
      await restore({...sampleBackup().tables, 'vet_visits': []});
      expect(writes, ['POST vet_visits']);
    });
  });

  test('a lost connection stops it all', () async {
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((_) async => throw const SocketException('down')),
    );
    final repository = BackupRepository(client, DocumentsRepository(client, _NoFiles()), videos);
    await expectLater(
      repository.save(
        BackupWriter(OutputMemoryStream(), madeOn: DateTime(2026)),
        now: DateTime(2026),
        onProgress: (_, _) {},
      ),
      throwsA(isA<SocketException>()),
    );
  });
}
