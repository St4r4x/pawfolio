import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/pets_repository.dart';
import 'package:pawfolio/repositories/reminders_repository.dart';
import 'package:pawfolio/repositories/treatments_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

void main() {
  test('fetchUpcoming tells what each reminder comes from', () async {
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient(
        (request) async => Response(
          '[{"pet_id":"p1","label":"Rage","due_date":"2024-06-14","source":"vaccination","record_id":"v1"},'
          '{"pet_id":"p1","label":"Contrôle","due_date":"2024-06-20","source":"vet_visit","record_id":"r1"}]',
          200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );
    addTearDown(client.dispose);

    final items = await RemindersRepository(client).fetchUpcoming({'p1': 'Rex'});

    expect(items.map((item) => (item.label, item.source, item.recordId)), [
      ('Rage', ReminderSource.vaccination, 'v1'),
      ('Contrôle', ReminderSource.vetVisit, 'r1'),
    ]);
  });

  test('deleting a pet also deletes its photo, and survives a storage failure', () async {
    final requests = <String>[];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        requests.add('${request.method} ${request.url.path}?${request.url.query} ${request.body}');
        final isStorage = request.url.path.startsWith('/storage');
        return Response(isStorage ? '{"message":"down"}' : '', isStorage ? 500 : 204, request: request);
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

    expect(requests.first, startsWith('DELETE /rest/v1/pets?id=eq.p1'));
    expect(requests[1], startsWith('DELETE /storage/v1/object/pet-photos'));
    expect(requests[1], contains('u1/1.jpg'));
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
        id: '',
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
          'pet_id': 'p1',
          'type': 'dewormer',
          'name': 'Milbemax',
          'date_given': '2026-12-24',
          'next_due_date': null,
          'snoozed_until': null,
          'notes': null,
          'reference': null,
        },
      },
      {'snoozed_until': '2026-12-25'},
    ]);
  });
}
