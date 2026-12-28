import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:pawfolio/documents.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/repositories/documents_repository.dart';
import 'package:pawfolio/repositories/kept_files.dart';
import 'package:pawfolio/repositories/kept_files_io.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

PetDocument _document(
  String path, {
  int day = 1,
  DateTime? takenOn,
  String mimeType = 'application/pdf',
}) => PetDocument(
  id: path,
  petId: 'p1',
  name: path,
  path: path,
  mimeType: mimeType,
  createdAt: DateTime(2026, 12, day),
  takenOn: takenOn,
);

/// A phone with no room left.
class _FullPhone extends Fake implements KeptFiles {
  @override
  Future<Uint8List?> read(String path) async => null;

  @override
  Future<void> write(String path, Uint8List bytes) async =>
      throw const FileSystemException('No space left on device');
}

void main() {
  late Directory cache;
  late PhoneFiles phone;

  setUp(() {
    cache = Directory.systemTemp.createTempSync('pawfolio');
    addTearDown(() => cache.deleteSync(recursive: true));
    phone = PhoneFiles(cache: () async => cache);
  });

  group('the files on the phone', () {
    test('are found again by their path in the bucket', () async {
      expect(await phone.read('u1/p1/a.pdf'), isNull);
      expect(await phone.list(), isEmpty);

      await phone.write('u1/p1/a.pdf', utf8.encode('one'));
      await phone.write('u1/p1/b.jpg', utf8.encode('two'));

      // Another launch of the app.
      final later = PhoneFiles(cache: () async => cache);
      expect(utf8.decode((await later.read('u1/p1/a.pdf'))!), 'one');
      expect(await later.list(), {'u1/p1/a.pdf', 'u1/p1/b.jpg'});

      // Where res/xml/files.xml lets a PDF reader look.
      final file = await later.locate('u1/p1/a.pdf');
      expect(file, startsWith('${cache.path}/documents/'));
      expect(File(file!).readAsStringSync(), 'one');
      expect(await later.locate('u1/p1/c.pdf'), isNull);

      await later.remove(['u1/p1/a.pdf', 'u1/p1/c.pdf']);
      expect(await later.list(), {'u1/p1/b.jpg'});
      await later.clear();
      await later.clear();
      expect(await later.list(), isEmpty);
    });

    test('are not there until they are complete', () async {
      File('${cache.path}/documents/half.pdf.part')
        ..createSync(recursive: true)
        ..writeAsStringSync('%PDF');

      expect(await phone.list(), isEmpty);
      expect(await phone.read('half.pdf'), isNull);
    });
  });

  group('a document', () {
    late List<String> asked;

    /// The files each request to delete some was about.
    late List<List<String>> deleted;
    late Future<Response> Function(Request request) server;

    setUp(() {
      asked = [];
      deleted = [];
      server = (request) async => Response(request.url.pathSegments.last, 200);
    });

    DocumentsRepository repository({KeptFiles? on}) {
      final client = SupabaseClient(
        'http://localhost',
        'key',
        httpClient: MockClient((request) {
          asked.add('${request.method} ${request.url.pathSegments.last}');
          if (request.method == 'DELETE' && request.url.path.startsWith('/storage')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            deleted.add([...body['prefixes'] as List]..sort());
          }
          return server(request);
        }),
      );
      addTearDown(client.dispose);
      return DocumentsRepository(client, on ?? phone);
    }

    Future<Response> unreachable(Request request) async =>
        throw ClientException('Failed host lookup');

    test('is downloaded once, then opens without a connection', () async {
      final documents = repository();
      // The list and the page that opens want it at the same time.
      final both = await Future.wait([
        documents.download('u1/p1/a.pdf'),
        documents.download('u1/p1/a.pdf'),
      ]);
      expect(both.map(utf8.decode), ['a.pdf', 'a.pdf']);
      expect(asked, ['GET a.pdf']);

      server = unreachable;
      expect(utf8.decode(await repository().download('u1/p1/a.pdf')), 'a.pdf');
      expect(await repository().locate('u1/p1/a.pdf'), endsWith('a.pdf'));
      expect(asked, ['GET a.pdf']);
      await expectLater(documents.download('u1/p1/b.pdf'), throwsA(isA<ClientException>()));
    });

    test('is asked for again after a failure', () async {
      final documents = repository();
      server = unreachable;
      await expectLater(documents.download('u1/p1/a.pdf'), throwsA(isA<ClientException>()));

      server = (_) async => Response('back', 200);
      expect(utf8.decode(await documents.download('u1/p1/a.pdf')), 'back');
    });

    test('still opens when the phone can keep nothing', () async {
      final documents = repository(on: _FullPhone());
      expect(utf8.decode(await documents.download('u1/p1/a.pdf')), 'a.pdf');
    });

    test('that is sent, or deleted, needs no download either', () async {
      server = (request) async => switch (request.url.path) {
        '/rest/v1/pets' => Response('{"owner_id":"u2"}', 200, request: request),
        final path when path.startsWith('/rest') => Response('', 201, request: request),
        _ => Response('{"Key":"k","Id":"i"}', 200, request: request),
      };
      final documents = repository();
      await documents.add(
        PickedDocument.check('Ordonnance.pdf', utf8.encode('%PDF-1.7')),
        petId: 'p1',
      );

      final path = (await phone.list()).single;
      expect(path, startsWith('u2/p1/'));
      expect(utf8.decode((await documents.kept(path))!), '%PDF-1.7');

      server = (request) async => Response('[]', 200, request: request);
      await documents.delete(_document(path));
      expect(await phone.list(), isEmpty);
    });

    test('is kept before anyone opens it, the latest first', () async {
      await phone.write('u1/p1/gone.pdf', utf8.encode('gone'));
      await phone.write('u1/p1/b.pdf', utf8.encode('there'));

      await repository().keepAll([
        _document('u1/p1/a.pdf'),
        _document('u1/p1/b.pdf', day: 2),
        _document('u1/p1/c.pdf', day: 3),
      ]);

      expect(asked, ['GET c.pdf', 'GET a.pdf']);
      expect(await phone.list(), {'u1/p1/a.pdf', 'u1/p1/b.pdf', 'u1/p1/c.pdf'});
    });

    test('comes before the photos of an album', () async {
      final taken = DateTime(2026, 12);
      await repository().keepAll([
        _document('u1/p1/a.jpg', day: 9, takenOn: taken),
        _document('u1/p1/b.pdf', day: 2),
        _document('u1/p1/c.jpg', day: 8, takenOn: taken),
        _document('u1/p1/d.pdf', day: 3),
      ]);

      expect(asked, ['GET d.pdf', 'GET b.pdf', 'GET a.jpg', 'GET c.jpg']);
    });

    test('that is a video is only kept once watched, unlike the picture of it', () async {
      final video = _document('u1/p1/a.mp4', mimeType: 'video/mp4');
      await repository().keepAll([video]);
      expect(asked, ['GET a.jpg']);
      expect(await phone.list(), {'u1/p1/a.jpg'});

      expect(await repository().locate('u1/p1/a.mp4'), endsWith('a.mp4'));
      await repository().keepAll([video]);
      expect(asked, ['GET a.jpg', 'GET a.mp4']);
      expect(await phone.list(), {'u1/p1/a.jpg', 'u1/p1/a.mp4'});
      await repository().keepAll([]);
      expect(await phone.list(), isEmpty);
    });

    group('that is a video', () {
      late List<String> refused;

      setUp(() {
        refused = [];
        server = (request) async => switch (request.url.path) {
          final path when refused.any(path.endsWith) => Response(
            '{"message":"refused"}',
            400,
            request: request,
          ),
          '/rest/v1/pets' => Response('{"owner_id":"u2"}', 200, request: request),
          final path when path.startsWith('/rest') => Response('', 201, request: request),
          _ when request.method == 'DELETE' => Response('[]', 200, request: request),
          _ => Response('{"Key":"k","Id":"i"}', 200, request: request),
        };
      });

      final video = PickedDocument(
        name: 'Vidéo du 24 déc. 2026',
        type: DocumentType.mp4,
        bytes: utf8.encode('video'),
        picture: utf8.encode('picture'),
      );

      String ends(String request) => request.replaceAll(RegExp(r'[\w-]{36}'), 'id');

      test('is sent with its picture, and deleted with it', () async {
        final documents = repository();
        await documents.add(video, petId: 'p1');
        expect(asked.map(ends), ['GET pets', 'POST id.mp4', 'POST id.jpg', 'POST documents']);
        final files = await phone.list();
        expect(files, hasLength(2));

        final path = files.firstWhere((path) => path.endsWith('.mp4'));
        expect(files, contains(PetDocument.pictureOfVideo(path)));
        await documents.delete(_document(path, mimeType: 'video/mp4'));
        expect(await phone.list(), isEmpty);
        expect(deleted.single, files.toList()..sort());
      });

      test('leaves nothing behind when it could not be sent', () async {
        refused = ['.jpg'];
        await expectLater(repository().add(video, petId: 'p1'), throwsA(isA<Exception>()));
        expect(asked, isNot(contains('POST documents')));
        expect(deleted.single, hasLength(2));
        expect(await phone.list(), isEmpty);
      });
    });

    test('that is refused does not hold back the others, unlike a lost connection', () async {
      final wanted = [_document('u1/p1/a.pdf'), _document('u1/p1/b.pdf', day: 2)];
      server = (request) async => request.url.path.endsWith('b.pdf')
          ? Response('{"message":"Object not found"}', 404)
          : Response('ok', 200);
      await repository().keepAll(wanted);
      expect(await phone.list(), {'u1/p1/a.pdf'});

      await phone.clear();
      asked.clear();
      server = unreachable;
      await repository().keepAll(wanted);
      expect(asked, ['GET b.pdf']);
    });

    test('waits for the next time once a lot was downloaded', () async {
      server = (_) async => Response.bytes(Uint8List(maxDocumentBytes), 200);
      final wanted = [for (var day = 1; day <= 8; day++) _document('u1/p1/$day.pdf', day: day)];
      final documents = repository();
      await documents.keepAll(wanted);
      await documents.keepAll(wanted);
      expect(asked, hasLength(5));

      await repository().keepAll(wanted);
      expect(await phone.list(), hasLength(8));
    });
  });
}
