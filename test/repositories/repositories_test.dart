import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:pawfolio/date_only.dart';
import 'package:pawfolio/documents.dart';
import 'package:pawfolio/doses.dart';
import 'package:pawfolio/models/favorite_vet.dart';
import 'package:pawfolio/models/food_bag.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/models/ration.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/documents_repository.dart';
import 'package:pawfolio/repositories/favorite_vets_repository.dart';
import 'package:pawfolio/repositories/food_bags_repository.dart';
import 'package:pawfolio/repositories/kept_files.dart';
import 'package:pawfolio/repositories/moments_repository.dart';
import 'package:pawfolio/repositories/offline_copies.dart';
import 'package:pawfolio/repositories/pets_repository.dart';
import 'package:pawfolio/repositories/rations_repository.dart';
import 'package:pawfolio/repositories/reminders_repository.dart';
import 'package:pawfolio/repositories/treatments_repository.dart';
import 'package:pawfolio/vets/vet_clinic.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException, SupabaseClient;

/// See kept_documents_test.dart.
class _NoFiles extends Fake implements KeptFiles {}

void main() {
  group('without a connection, fetchUpcoming', () {
    RemindersRepository offline({Rows? copyOfReminders}) => RemindersRepository(
      SupabaseClient('http://localhost', 'key'),
      load: (name, _) async => switch (copyOfReminders) {
        final rows? when name == 'upcoming_reminders' => rows,
        _ => throw ClientException('down'),
      },
    );

    test('fails with an error the app has words for', () async {
      await expectLater(
        offline().fetchUpcoming({'p1': 'Rex'}),
        throwsA(isA<ClientException>()),
      );
    });

    test('gives the other reminders when there is no copy of the doses yet', () async {
      final items = await offline(
        copyOfReminders: [
          {
            'pet_id': 'p1',
            'label': 'Rage',
            'due_date': '2024-06-15',
            'source': 'vaccination',
            'record_id': 'v1',
          },
        ],
      ).fetchUpcoming({'p1': 'Rex'});
      expect(items.single.label, 'Rage');
    });
  });

  test('fetchUpcoming tells what each reminder comes from', () async {
    final requests = <Uri>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        requests.add(request.url);
        return Response(
          request.url.path.endsWith('/upcoming_reminders')
              ? '[{"pet_id":"p1","label":"Rage","due_date":"2024-06-14","source":"vaccination","record_id":"v1"},'
                    '{"pet_id":"p1","label":"Contrôle","due_date":"2024-06-20","source":"vet_visit","record_id":"r1"},'
                    '{"pet_id":"p1","label":"Milbemax","due_date":"2024-06-21","source":"treatment","record_id":"t9","amount":"2 comprimés"}]'
              : request.url.path.endsWith('/care_routines')
              ? '[{"id":"c1","pet_id":"p1","kind":"nails","every":1,"unit":"month",'
                    '"due_from":"2024-05-01","done_on":"2024-05-20","done_by":"u2"}]'
              : '[{"id":"t1","pet_id":"p1","type":"other","name":"Amoxicilline","date_given":"2024-06-10",'
                    '"dose_times":["08:00:00","20:00:00"],"last_day":"2024-06-16",'
                    '"treatment_doses":[{"day":"2024-06-12","number":0}]},'
                    '{"id":"t2","pet_id":"p1","type":"other","name":"Fini","date_given":"2024-06-10",'
                    '"dose_times":["08:00:00"],"last_day":"2024-06-11","treatment_doses":[]},'
                    '{"id":"t3","pet_id":"p1","type":"other","name":"Apoquel","date_given":"2024-06-11",'
                    '"dose_times":null,"spaced_times":["08:00:00"],"every_days":2,"last_day":null,'
                    '"stock":1.00,"stock_per_dose":0.50,"treatment_doses":[]}]',
          200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.dispose);

    final items = await RemindersRepository(
      client,
    ).fetchUpcoming({'p1': 'Rex'}, now: DateTime(2024, 6, 12, 9));

    expect(items.map((item) => (item.label, item.source, item.recordId)), [
      ('Rage', ReminderSource.vaccination, 'v1'),
      ('Contrôle', ReminderSource.vetVisit, 'r1'),
      ('Milbemax', ReminderSource.treatment, 't9'),
      ('Amoxicilline', ReminderSource.treatment, 't1'),
      ('Apoquel', ReminderSource.treatment, 't3'),
      ('Apoquel à racheter', ReminderSource.stock, 't3'),
      ('Griffes', ReminderSource.routine, 'c1'),
    ]);
    expect(items[2].title, 'Milbemax, 2 comprimés');
    expect(items[3].dose?.at, DateTime(2024, 6, 12, 20));
    expect(items[3].petName, 'Rex');
    // The 11th and the 13th, then nothing is left for the 15th.
    expect(items[4].dose?.at, DateTime(2024, 6, 13, 8));
    expect(items[5].dueDate, DateTime(2024, 6, 17));
    expect(items.last.dueDate, DateTime(2024, 6, 20));
    // Those that are over, and doses nothing shows, stay on the server.
    expect(
      requests.singleWhere((url) => url.path.endsWith('/treatments')).queryParametersAll,
      {
        'select': ['*,treatment_doses(day,number,given_by,given_at,sitter)'],
        'or': [
          '(dose_times.not.is.null,spaced_times.not.is.null)',
          '(last_day.is.null,last_day.gte.2024-06-11)',
        ],
        'treatment_doses.day': ['gte.2024-06-11'],
      },
    );
  });

  test('fetchUpcoming works out the next weighings', () async {
    final requests = <Uri>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        requests.add(request.url);
        return Response(
          request.url.path.endsWith('/pets')
              ? '[{"id":"p1","weigh_every":"month","weighing_from":"2024-05-01",'
                    '"weight_entries":[{"recorded_at":"2024-05-14"}]},'
                    '{"id":"p2","weigh_every":"week","weighing_from":"2024-06-10","weight_entries":[]},'
                    '{"id":"p3","weigh_every":"year","weighing_from":"2024-06-10","weight_entries":[]}]'
              : '[]',
          200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.dispose);

    final items = await RemindersRepository(client).fetchUpcoming({'p1': 'Rex', 'p2': 'Mia'});

    expect(items.map((item) => (item.petName, item.source, item.dueDate)), [
      ('Rex', ReminderSource.weighing, DateTime(2024, 6, 14)),
      ('Mia', ReminderSource.weighing, DateTime(2024, 6, 10)),
    ]);
    // Only the last weighing of each.
    expect(requests.singleWhere((url) => url.path.endsWith('/pets')).queryParameters, {
      'select': 'id,weigh_every,weighing_from,weight_entries(recorded_at)',
      'weigh_every': 'not.is.null',
      'weight_entries.order': 'recorded_at.desc.nullslast',
      'weight_entries.limit': '1',
    });
  });

  test('only the meals and walks of the week are asked for', () async {
    final requests = <Uri>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        requests.add(request.url);
        String row(String id, String kind, DateTime at) =>
            '{"id":"$id","pet_id":"p1","kind":"$kind","happened_at":"${at.toUtc().toIso8601String()}"}';
        return Response(
          '[${[
            row('m1', 'meal', DateTime(2024, 6, 12, 8)),
            // Neither one from a later version of the app, nor what an old copy still has.
            row('m2', 'nap', DateTime(2024, 6, 12, 7)),
            row('m3', 'walk', DateTime(2024, 6, 5, 23)),
          ].join(',')}]',
          200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.dispose);

    final moments = await MomentsRepository(client).fetchLatest(now: DateTime(2024, 6, 12, 9));
    expect([for (final moment in moments) moment.id], ['m1']);
    expect(requests.single.queryParameters, {
      'select': '*',
      'happened_at': 'gte.${DateTime(2024, 6, 6).toUtc().toIso8601String()}',
      'order': 'happened_at.desc.nullslast',
    });
  });

  test('ticking a dose twice counts once, and can be taken back', () async {
    final requests = <String>[];
    final bodies = <String>[];
    final preferences = <String?>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        requests.add('${request.method} ${request.url.path}?${request.url.query}');
        bodies.add(request.body);
        preferences.add(request.headers['Prefer'] ?? request.headers['prefer']);
        return switch (request.method) {
          // Only what was added comes back: nothing, the second time.
          'POST' => Response(requests.length == 1 ? '[{"number":1}]' : '[]', 200, request: request),
          'GET' => Response(
            '{"given_by":"u2","given_at":"2026-12-24T19:12:00+00:00"}',
            200,
            request: request,
          ),
          _ => Response('', 204, request: request),
        };
      }),
    );
    addTearDown(client.dispose);
    final repository = TreatmentsRepository(client);
    final dose = Dose(DateTime(2026, 12, 24), 1, const TimeOfDay(hour: 20, minute: 0));

    expect(await repository.give('t1', dose), isNull);
    expect(await repository.give('t1', dose), (
      by: 'u2',
      at: DateTime.utc(2026, 12, 24, 19, 12).toLocal(),
      sitter: null,
    ));
    await repository.takeBack('t1', dose);

    const key = 'treatment_id=eq.t1&day=eq.2026-12-24&number=eq.1';
    expect(requests, [
      startsWith('POST /rest/v1/treatment_doses?'),
      startsWith('POST /rest/v1/treatment_doses?'),
      'GET /rest/v1/treatment_doses?select=given_by%2Cgiven_at%2Csitter&$key',
      'DELETE /rest/v1/treatment_doses?$key',
    ]);
    // The database adds who and when.
    expect(jsonDecode(bodies.first), {'treatment_id': 't1', 'day': '2026-12-24', 'number': 1});
    expect(preferences.first, contains('resolution=ignore-duplicates'));
  });

  test('what is left of a treatment is only written when it was counted again', () async {
    final requests = <String>[];
    final bodies = <Object?>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        requests.add('${request.method} ${request.url.path}');
        bodies.add(jsonDecode(request.body));
        return Response('', 204, request: request);
      }),
    );
    addTearDown(client.dispose);
    final repository = TreatmentsRepository(client);
    final treatment = Treatment(
      id: 't1',
      petId: 'p1',
      type: 'other',
      name: 'Apoquel',
      dateGiven: DateTime(2026, 12, 24),
      doseTimes: const [TimeOfDay(hour: 8, minute: 0)],
      weekdays: const [1, 4],
      stock: 6,
    );

    await repository.update(treatment);
    await repository.update(treatment, counted: true);
    await repository.restock('t1', 30);

    expect(bodies.first, isNot(contains('stock')));
    // Versions of the app from before would give it every day.
    expect(
      bodies.first,
      allOf(
        containsPair('dose_times', null),
        containsPair('spaced_times', ['08:00']),
        containsPair('weekdays', [1, 4]),
      ),
    );
    expect(bodies[1], containsPair('stock', 6));
    expect(requests.last, 'POST /rest/v1/rpc/restock_treatment');
    expect(bodies.last, {'treatment': 't1', 'bought': 30});
  });

  test('a deleted treatment comes back with its doses', () async {
    final bodies = <String, Object?>{};
    final methods = <String>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        methods.add('${request.method} ${request.url.pathSegments.last}');
        bodies[request.url.pathSegments.last] = jsonDecode(request.body);
        return Response(
          request.url.pathSegments.last == 'treatment_doses' ? '[{"number":0}]' : '',
          201,
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);

    await TreatmentsRepository(client).create(
      Treatment(
        id: 't1',
        petId: 'p1',
        type: 'other',
        name: 'Amoxicilline',
        dateGiven: DateTime(2026, 12, 24),
        stock: 9,
        doseTimes: const [TimeOfDay(hour: 8, minute: 0)],
        given: {
          (day: DateTime(2026, 12, 24), number: 0): (
            by: 'u2',
            at: DateTime.utc(2026, 12, 24, 7, 12).toLocal(),
            sitter: null,
          ),
        },
      ),
    );

    // The database took these doses off what was left, which already was without them.
    expect(methods, ['POST treatments', 'POST treatment_doses', 'PATCH treatments']);
    expect(bodies['treatments'], {'stock': 9});
    expect(bodies['treatment_doses'], {
      'treatment_id': 't1',
      'day': '2026-12-24',
      'number': 0,
      'given_by': 'u2',
      'given_at': '2026-12-24T07:12:00.000Z',
      'sitter': null,
    });
  });

  test('deleting a pet also deletes its files, and survives a storage failure', () async {
    final requests = <String>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        requests.add('${request.method} ${request.url.path}?${request.url.query} ${request.body}');
        if (request.url.path.startsWith('/storage')) {
          return Response('{"message":"down"}', 500, request: request);
        }
        return request.method == 'GET'
            ? Response('[{"path":"u1/p1/a.pdf"},{"path":"u1/p1/b.jpg"}]', 200, request: request)
            : Response('', 204, request: request);
      }),
    );
    addTearDown(client.dispose);

    await SupabasePetsRepository(client).delete(
      const Pet(
        id: 'p1',
        ownerId: 'u1',
        name: 'Rex',
        species: 'dog',
        photoUrl: 'http://localhost/storage/v1/object/public/pet-photos/u1/1.jpg',
      ),
    );

    expect(requests, hasLength(4));
    expect(requests[0], startsWith('GET /rest/v1/documents?select=path&pet_id=eq.p1'));
    expect(requests[1], startsWith('DELETE /rest/v1/pets?id=eq.p1'));
    expect(requests[2], startsWith('DELETE /storage/v1/object/pet-photos'));
    expect(requests[2], contains('u1/1.jpg'));
    expect(requests[3], startsWith('DELETE /storage/v1/object/pet-documents'));
    expect(requests[3], allOf(contains('u1/p1/a.pdf'), contains('u1/p1/b.jpg')));
  });

  test('only a photo of the album says when it was taken', () async {
    final bodies = <Object?>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        if (request.url.path.startsWith('/storage')) {
          return Response('{"Id":"1","Key":"1"}', 200, request: request);
        }
        if (request.method == 'GET') {
          return Response('{"owner_id":"u1"}', 200, request: request);
        }
        bodies.add(jsonDecode(request.body));
        return Response('', 204, request: request);
      }),
    );
    addTearDown(client.dispose);
    final repository = DocumentsRepository(client, _NoFiles());
    final file = PickedDocument.check('Photo', Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]));

    await repository.add(file, petId: 'p1');
    await repository.add(file, petId: 'p1', takenOn: DateTime(2026, 7, 14));
    await repository.describe(
      PetDocument(
        id: 'd1',
        petId: 'p1',
        name: 'Photo',
        path: 'u1/p1/1.jpg',
        mimeType: 'image/jpeg',
        createdAt: DateTime(2026, 12, 24),
        takenOn: DateTime(2026, 7, 14),
      ),
      takenOn: DateTime(2026, 7, 13),
      caption: 'À la mer',
    );

    expect(bodies[0], isNot(contains('taken_on')));
    expect(bodies[1], containsPair('taken_on', '2026-07-14'));
    expect(bodies[2], {'name': 'À la mer', 'taken_on': '2026-07-13'});
  });

  test('"Fait" and "Reporter" match what the database expects', () async {
    final requests = <String>[];
    final bodies = <Object?>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        requests.add('${request.method} ${request.url.path}?${request.url.query}');
        bodies.add(jsonDecode(request.body));
        return Response('', 204, request: request);
      }),
    );
    addTearDown(client.dispose);
    final repository = TreatmentsRepository(client);

    await repository.renew(
      't1',
      Treatment(
        id: 't2',
        petId: 'p1',
        type: 'dewormer',
        name: 'Milbemax',
        dateGiven: DateTime(2026, 12, 24),
      ),
    );
    await repository.snooze('t1', DateTime(2026, 12, 25));

    expect(requests, [
      'POST /rest/v1/rpc/renew_treatment?',
      'PATCH /rest/v1/treatments?id=eq.t1',
    ]);
    expect(bodies, [
      {
        'previous_id': 't1',
        'renewed': {
          'id': 't2',
          'pet_id': 'p1',
          'type': 'dewormer',
          'name': 'Milbemax',
          'date_given': '2026-12-24',
          'next_due_date': null,
          'snoozed_until': null,
          'notes': null,
          'reference': null,
          'amount': null,
          'dose_times': null,
          'spaced_times': null,
          'every_days': null,
          'weekdays': null,
          'last_day': null,
          'stock': null,
          'stock_per_dose': 1,
          'price': null,
          'reimbursed': null,
        },
      },
      {'snoozed_until': '2026-12-25'},
    ]);
  });

  group('documents', () {
    // Signed in, without any server: an access token that is still valid.
    final session = jsonEncode({
      'access_token': [
        for (final part in [
          {'alg': 'HS256', 'typ': 'JWT'},
          {'sub': 'u1', 'exp': 4102444800},
        ])
          base64Url.encode(utf8.encode(jsonEncode(part))).replaceAll('=', ''),
        'signature',
      ].join('.'),
      'token_type': 'bearer',
      'refresh_token': 'r',
      'expires_in': 3600,
      'user': {
        'id': 'u1',
        'aud': 'authenticated',
        'app_metadata': <String, dynamic>{},
        'user_metadata': <String, dynamic>{},
        'created_at': '2026-01-01T00:00:00Z',
      },
    });
    final file = PickedDocument.check('Ordonnance.pdf', utf8.encode('%PDF-1.7'));

    Request upload(List<Request> requests) =>
        requests.firstWhere((request) => request.url.path.startsWith('/storage'));

    Future<(DocumentsRepository, List<Request>)> repository({bool refuseRow = false}) async {
      final requests = <Request>[];
      final client = SupabaseClient(
        'http://localhost',
        'key',
        httpClient: MockClient((request) async {
          requests.add(request);
          if (request.url.path == '/rest/v1/pets') {
            return Response('{"owner_id":"u2"}', 200, request: request);
          }
          final isRow = request.url.path == '/rest/v1/documents';
          if (isRow && refuseRow) return Response('{"message":"no"}', 403, request: request);
          return isRow
              ? Response('', 201, request: request)
              : Response('{"Key":"k","Id":"i"}', 200, request: request);
        }),
      );
      addTearDown(client.dispose);
      await client.auth.setInitialSession(session);
      return (DocumentsRepository(client, _NoFiles()), requests);
    }

    test("go in the folder of the pet's owner, then get a row", () async {
      final (documents, requests) = await repository();

      await documents.add(
        file,
        petId: 'p1',
        record: (source: DocumentSource.vetVisit, id: 'r1'),
      );

      expect(
        upload(requests).url.path,
        matches(r'^/storage/v1/object/pet-documents/u2/p1/[0-9a-f-]{36}\.pdf$'),
      );
      final row = jsonDecode(requests.last.body) as Map<String, dynamic>;
      expect(row, {
        'pet_id': 'p1',
        'source': 'vet_visit',
        'record_id': 'r1',
        'name': 'Ordonnance.pdf',
        'path': upload(requests).url.path.split('/pet-documents/').last,
        'mime_type': 'application/pdf',
      });
    });

    test('are renamed without touching the file', () async {
      final (documents, requests) = await repository();

      await documents.rename(
        PetDocument(
          id: 'd1',
          petId: 'p1',
          name: 'scan.pdf',
          path: 'u2/p1/a.pdf',
          mimeType: 'application/pdf',
          createdAt: DateTime(2026),
        ),
        'Ordonnance',
      );

      final request = requests.single;
      expect((request.method, request.url.path, request.url.query), (
        'PATCH',
        '/rest/v1/documents',
        'id=eq.d1',
      ));
      expect(jsonDecode(request.body), {'name': 'Ordonnance'});
    });

    test('do not leave a file behind when the row is refused', () async {
      final (documents, requests) = await repository(refuseRow: true);

      await expectLater(documents.add(file, petId: 'p1'), throwsA(isA<PostgrestException>()));

      expect(requests.last.method, 'DELETE');
      expect(requests.last.body, contains(upload(requests).url.path.split('/pet-documents/').last));
    });
  });

  test('a ration is saved whole, the first time as the next', () async {
    final requests = <String>[];
    final bodies = <String>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        requests.add('${request.method} ${request.url.path}?${request.url.query}');
        bodies.add(request.body);
        return request.method == 'GET'
            ? Response('[]', 200, request: request)
            : Response('', 204, request: request);
      }),
    );
    addTearDown(client.dispose);
    final repository = RationsRepository(client);
    const ration = Ration(petId: 'p1', food: PetFood.dry, meals: 2);

    expect(await repository.fetchForPet('p1'), isNull);
    await repository.save(ration);
    await repository.delete('p1');
    expect(requests, [
      'GET /rest/v1/rations?select=%2A&pet_id=eq.p1',
      'POST /rest/v1/rations?',
      'DELETE /rest/v1/rations?pet_id=eq.p1',
    ]);
    expect(jsonDecode(bodies[1]), ration.toJson());
  });

  test('a bag of food', () async {
    final requests = <String>[];
    final bodies = <String>[];
    final bag = FoodBag(
      petId: 'p1',
      others: const ['p2'],
      bagGrams: 3000,
      leftGrams: 1200,
      countedOn: DateTime(2026, 12, 24),
    );
    final client = SupabaseClient(
      'http://localhost',
      'anon-key',
      httpClient: MockClient((request) async {
        requests.add('${request.method} ${request.url.path}?${request.url.query}');
        bodies.add(request.body);
        return Response(
          request.method == 'GET' ? jsonEncode([bag.toJson()]) : '[]',
          200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.dispose);
    final repository = FoodBagsRepository(client);
    expect((await repository.fetchAll()).single.toJson(), bag.toJson());
    await repository.save(bag);
    await repository.delete('p1');
    expect(requests, [
      'GET /rest/v1/food_bags?select=%2A&order=created_at.asc.nullslast',
      'POST /rest/v1/food_bags?',
      'DELETE /rest/v1/food_bags?pet_id=eq.p1',
    ]);
    expect(jsonDecode(bodies[1]), bag.toJson());
  });

  test('a favorite vet keeps what the search said about its hours', () async {
    final requests = <String>[];
    final bodies = <Map<String, dynamic>>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        requests.add('${request.method} ${request.url.path}?${request.url.query}');
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return Response('', 204, request: request);
      }),
    );
    addTearDown(client.dispose);
    final repository = FavoriteVetsRepository(client);
    const clinic = VetClinic(
      id: 'node/1',
      name: 'Clinique',
      website: 'https://parc.fr',
      hours: '24/7',
      takesEmergencies: true,
    );

    await repository.add(clinic);
    await repository.noteHours(clinic);
    await repository.add(const VetClinic(id: 'manual/1', name: 'À la main'));
    await repository.update(const FavoriteVet(id: 'f1', clinic: clinic));
    await repository.noteWebsite(clinic);

    final hours = {
      'opening_hours': '24/7',
      'takes_emergencies': true,
      'hours_seen_on': dateOnly(DateTime.now()),
    };
    expect(bodies[0], allOf([for (final it in hours.entries) containsPair(it.key, it.value)]));
    expect(requests[1], 'PATCH /rest/v1/favorite_vets?place_id=eq.node%2F1');
    expect(bodies[1], hours);
    expect(bodies[2]['hours_seen_on'], isNull);
    // Typing a number says nothing about when it is open.
    expect(bodies[3], isNot(contains('opening_hours')));
    expect((bodies[0]['website'], bodies[3]['website']), ('https://parc.fr', 'https://parc.fr'));
    // One that was typed is better than the search's.
    expect(requests[4], 'PATCH /rest/v1/favorite_vets?place_id=eq.node%2F1&website=is.null');
    expect(bodies[4], {'website': 'https://parc.fr'});
  });

  test('the target weight and the care are set, and removed, on their own', () async {
    final bodies = <Object?>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        bodies.add(jsonDecode(request.body));
        return Response('', 204, request: request);
      }),
    );
    addTearDown(client.dispose);
    final repository = SupabasePetsRepository(client);

    await repository.setTargetWeight('p1', (min: 30, max: 33.5));
    await repository.setTargetWeight('p1', null);
    await repository.setCare('p1', (meals: 'Croquettes', habits: null, contact: '06'));

    expect(bodies, [
      {'target_weight_min': 30, 'target_weight_max': 33.5},
      {'target_weight_min': null, 'target_weight_max': null},
      {'meals': 'Croquettes', 'habits': null, 'care_contact': '06'},
    ]);
  });
}
