import 'dart:convert';

import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:pawfolio/doses.dart';
import 'package:pawfolio/models/moment.dart';
import 'package:pawfolio/repositories/sitter_repository.dart';
import 'package:pawfolio/repositories/sittings_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late List<(String, Object?)> asked;
  late Object? Function(Request request) answer;

  SupabaseClient client() {
    asked = [];
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        asked.add((
          '${request.method} ${Uri.decodeFull('${request.url}'.replaceFirst('http://localhost/rest/v1/', ''))}',
          request.body.isEmpty ? null : jsonDecode(request.body),
        ));
        return Response(
          jsonEncode(answer(request)),
          200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.dispose);
    return client;
  }

  const row = {
    'id': 's1',
    'owner_id': 'u1',
    'secret': 'abc',
    'sitter': 'Léa',
    'from_day': '2026-12-26',
    'until_day': '2027-01-02',
    'pet_ids': ['p1', 'p2'],
    'vet_id': null,
  };

  test('a stay is made of what the household chooses, and the rest comes back', () async {
    answer = (_) => row;
    final sitting = await SittingsRepository(client()).create((
      sitter: 'Léa',
      from: DateTime(2026, 12, 26),
      until: DateTime(2027, 1, 2),
      petIds: ['p1', 'p2'],
      vetId: null,
    ));
    expect(sitting.secret, 'abc');
    expect(sitting.petIds, ['p1', 'p2']);
    final (request, body) = asked.single;
    expect(request, startsWith('POST sittings'));
    // The database refuses anything else.
    expect(body, {
      'sitter': 'Léa',
      'from_day': '2026-12-26',
      'until_day': '2027-01-02',
      'pet_ids': ['p1', 'p2'],
      'vet_id': null,
    });
  });

  test('those that are over are left out', () async {
    answer = (_) => [row];
    final sittings = await SittingsRepository(
      client(),
    ).fetchCurrent(now: DateTime(2026, 12, 28, 23));
    expect(sittings.single.sitter, 'Léa');
    expect(asked.single.$1, contains('until_day=gte.2026-12-28'));
  });

  group('whoever has the link', () {
    const secret = '0b6f1c1e-0000-4000-8000-00000000abcd';
    final dose = Dose(DateTime(2026, 12, 26), 1, const TimeOfDay(hour: 20, minute: 0));

    test('gets nothing from one that was cut on its way, without asking', () async {
      answer = (_) => null;
      expect(await SitterRepository(client()).fetch('0b6f1c1e'), isNull);
      expect(asked, isEmpty);
    });

    test('gets nothing once it is over', () async {
      answer = (_) => null;
      expect(await SitterRepository(client()).fetch(secret), isNull);
      expect(asked.single.$1, 'POST rpc/sitter_sheet');
      expect(asked.single.$2, {'link': secret});
    });

    test('gets nothing either once there is no pet left', () async {
      answer = (_) => {
        'sitter': 'Léa',
        'host': null,
        'from_day': '2026-12-26',
        'until_day': '2027-01-02',
        'vet': null,
        'pets': null,
      };
      expect(await SitterRepository(client()).fetch(secret), isNull);
    });

    test('notes and takes back through the link alone', () async {
      answer = (request) => switch (request.url.pathSegments.last) {
        'sitter_note_moment' => 'm1',
        'sitter_give_dose' => false,
        _ => null,
      };
      final repository = SitterRepository(client());
      expect(await repository.note(secret, 'p1', MomentKind.walk), 'm1');
      expect(await repository.give(secret, 't1', dose), isFalse);
      await repository.forget(secret, 'm1');
      await repository.takeBack(secret, 't1', dose);
      final onDose = {'link': secret, 'treatment': 't1', 'on_day': '2026-12-26', 'dose': 1};
      expect({for (final (request, body) in asked) request: body}, {
        'POST rpc/sitter_note_moment': {'link': secret, 'pet': 'p1', 'what': 'walk'},
        'POST rpc/sitter_give_dose': onDose,
        'POST rpc/sitter_forget_moment': {'link': secret, 'moment': 'm1'},
        'POST rpc/sitter_take_back_dose': onDose,
      });
    });
  });
}
