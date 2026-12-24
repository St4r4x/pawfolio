import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:pawfolio/repositories/household_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException, SupabaseClient;

void main() {
  late List<Request> requests;

  HouseholdRepository repository(String body, {int status = 200}) {
    requests = [];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        requests.add(request);
        return Response(
          body,
          status,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.dispose);
    return HouseholdRepository(client);
  }

  test('lists people, with or without a first name', () async {
    final people = await repository(
      '[{"user_id":"u1","first_name":"Zoé"},{"user_id":"u2","first_name":null}]',
    ).fetchPeople();

    expect(people, [(userId: 'u1', firstName: 'Zoé'), (userId: 'u2', firstName: null)]);
    expect(requests.single.url.path, '/rest/v1/rpc/household_people');
  });

  test('gives the code of an invitation', () async {
    expect(await repository('"ABCDEFGH"').invite(), 'ABCDEFGH');
    expect(requests.single.url.path, '/rest/v1/rpc/invite_to_household');
  });

  test('sends the code to join with', () async {
    await repository('', status: 204).join('ABCD-EFGH');

    expect(requests.single.url.path, '/rest/v1/rpc/join_household');
    expect(jsonDecode(requests.single.body), {'invitation': 'ABCD-EFGH'});
  });

  test('tells a refused code from a failure', () async {
    String error(String message) => '{"code":"P0001","message":"$message"}';

    for (final (message, explanation) in [
      ('invitation_unknown', "n'existe pas"),
      ('invitation_own', 'ton propre foyer'),
      ('household_already_shared', "Quitte-le d'abord"),
    ]) {
      await expectLater(
        repository(error(message), status: 400).join('ABCDEFGH'),
        throwsA(
          isA<RejectedInvitation>().having((e) => e.message, 'message', contains(explanation)),
        ),
      );
    }
    await expectLater(
      repository(error('out of disk'), status: 500).join('ABCDEFGH'),
      throwsA(isA<PostgrestException>()),
    );
  });

  test('a code is shown in two halves', () {
    expect(invitationLabel('ABCDEFGH'), 'ABCD-EFGH');
  });
}
