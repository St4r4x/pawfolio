import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/repositories/pets_repository.dart';
import 'package:pawfolio/repositories/reminders_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

void main() {
  test('fetchUpcoming marks vet visits as appointments, and only them', () async {
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient(
        (request) async => Response(
          '[{"pet_id":"p1","label":"Rage","due_date":"2024-06-14","source":"vaccination"},'
          '{"pet_id":"p1","label":"Contrôle","due_date":"2024-06-20","source":"vet_visit"}]',
          200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );
    addTearDown(client.dispose);

    final items = await RemindersRepository(client).fetchUpcoming({'p1': 'Rex'});

    expect(items.map((item) => (item.label, item.isAppointment)), [
      ('Rage', false),
      ('Contrôle', true),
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
}
