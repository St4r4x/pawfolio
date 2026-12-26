import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:pawfolio/repositories/change.dart';
import 'package:pawfolio/repositories/outbox.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException, PostgrestException;

void main() {
  String? user;
  late bool offline;
  late int count;
  late int caughtUp;
  late List<Change> sent;
  late List<String> events;

  /// What the server answers to each change. Throws when it can't be reached.
  late FutureOr<Map<String, dynamic>?> Function(Change change) server;

  Outbox outbox() => Outbox(
    userId: () => user,
    send: (change) async {
      final answer = await server(change);
      sent.add(change);
      return answer;
    },
    isOffline: () => offline,
    onCount: (value) => count = value,
    onSent: (change) async => events.add('sent ${change.kind.name}'),
    onTwice: (change, tick) async => events.add('twice ${tick['given_by']}'),
    onRefused: (change, _) async => events.add('refused ${change.kind.name}'),
    onCaughtUp: () => caughtUp++,
    patience: const Duration(milliseconds: 40),
    longest: const Duration(milliseconds: 80),
  );

  Never unreachable(Change _) => throw ClientException('Failed host lookup');

  Change weight(String id) => Change.put('weight_entries', {'id': id, 'pet_id': 'p1'});
  const dose = {'treatment_id': 't1', 'day': '2026-12-26', 'number': 0};

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    user = 'u1';
    offline = false;
    count = 0;
    caughtUp = 0;
    sent = [];
    events = [];
    server = (_) => null;
  });

  test('tells the server right away when it can', () async {
    server = (_) => {'given_by': 'u2'};
    expect(await outbox().save(Change.give(dose)), {'given_by': 'u2'});
    expect(events, ['sent give']);
    expect(await outbox().waiting(), isEmpty);
    // The screen that saved refreshes by itself.
    expect(caughtUp, 0);
  });

  test('says so when the server refuses', () async {
    server = (_) => throw const PostgrestException(message: '', code: '42501');
    await expectLater(outbox().save(weight('w1')), throwsA(isA<PostgrestException>()));
    expect(await outbox().waiting(), isEmpty);
  });

  test('keeps what it cannot send, and sends it in order later', () async {
    server = unreachable;
    final box = outbox();
    await box.save(weight('w1'));
    await box.save(Change.update('weight_entries', {'weight_kg': 5}, {'id': 'w1'}));
    await pumpEventQueue();
    expect(count, 2);
    expect(sent, isEmpty);

    // Another launch of the app, with a connection.
    server = (_) => null;
    await outbox().sendAll();
    expect([for (final change in sent) change.kind], [ChangeKind.put, ChangeKind.update]);
    expect(sent.first.values, {'id': 'w1', 'pet_id': 'p1'});
    expect((count, caughtUp), (0, 1));
    expect(await outbox().waiting(), isEmpty);
  });

  test('keeps the order beyond ten', () async {
    server = unreachable;
    final box = outbox();
    for (var i = 0; i < 12; i++) {
      await box.save(weight('w$i'));
    }
    expect(
      [for (final change in await box.waiting()) change.values['id']],
      [for (var i = 0; i < 12; i++) 'w$i'],
    );
  });

  test('does not jump the queue once the connection is back', () async {
    server = unreachable;
    final box = outbox();
    await box.save(weight('w1'));
    await pumpEventQueue();
    server = (_) => null;
    await box.save(weight('w2'));
    await pumpEventQueue();
    expect([for (final change in sent) change.values['id']], ['w1', 'w2']);
    expect(caughtUp, 1);
  });

  test('does not make someone wait for a server that is out of reach', () async {
    offline = true;
    final answer = Completer<Map<String, dynamic>?>();
    server = (_) => answer.future;
    await outbox().save(weight('w1')).timeout(const Duration(milliseconds: 20));
    expect(count, 1);
    answer.complete(null);
    await pumpEventQueue();
    expect((count, sent.length), (0, 1));
  });

  test('gives up on a slow answer, and sends again', () async {
    var asked = 0;
    server = (_) => ++asked == 1 ? Completer<Map<String, dynamic>?>().future : null;
    await outbox().save(weight('w1'));
    await pumpEventQueue();
    expect((asked, count), (2, 0));
  });

  test('drops what the server refuses, and goes on', () async {
    server = unreachable;
    final box = outbox();
    await box.save(weight('w1'));
    await box.save(Change.delete('expenses', {'id': 'e1'}));
    await pumpEventQueue();
    server = (change) => change.kind == ChangeKind.put
        ? throw const PostgrestException(message: '', code: '23503')
        : null;
    await box.sendAll();
    expect(events, ['refused put', 'sent delete']);
    expect((count, caughtUp), (0, 1));
  });

  test('waits for a session that is being renewed', () async {
    server = unreachable;
    final box = outbox();
    await box.save(weight('w1'));
    await pumpEventQueue();
    for (final error in <Object>[
      const PostgrestException(message: 'JWT expired', code: 'PGRST303'),
      const AuthException('expired'),
      const PostgrestException(message: '', code: '503'),
    ]) {
      server = (_) => throw error;
      await box.sendAll();
      expect(count, 1);
    }
    expect(events, isEmpty);
    expect(caughtUp, 0);
  });

  group('a dose', () {
    setUp(() => server = unreachable);

    test('keeps who gave it, and when', () async {
      final change = Change.give(dose);
      await outbox().save(change);
      final kept = (await outbox().waiting()).single;
      expect(kept.values, {
        'given_by': 'u1',
        'given_at': change.at.toUtc().toIso8601String(),
      });
      expect(kept.match, dose);
    });

    test('is reported when someone else had given it as well', () async {
      final box = outbox();
      await box.save(Change.give(dose));
      await pumpEventQueue();
      server = (_) => {'given_by': 'u2', 'given_at': '2026-12-26T07:12:00Z'};
      await box.sendAll();
      expect(events, ['sent give', 'twice u2']);
    });

    test('is not when the server had heard of it, and its answer was lost', () async {
      final box = outbox();
      await box.save(Change.give(dose));
      await pumpEventQueue();
      server = (_) => {'given_by': 'u1', 'given_at': '2026-12-26T07:12:00Z'};
      await box.sendAll();
      expect(events, ['sent give']);
    });

    test('taken back leaves the one of someone else alone', () async {
      final box = outbox();
      await box.save(Change.give(dose));
      await box.save(Change.delete(Change.dosesTable, dose));
      await pumpEventQueue();
      server = (change) => change.kind == ChangeKind.give ? {'given_by': 'u2'} : null;
      await box.sendAll();
      expect(events, ['sent give', 'sent delete']);
      expect(sent.last.match, {...dose, 'given_by': 'u1'});
    });

    test('of before is taken back whoever gave it', () async {
      final box = outbox();
      await box.save(Change.delete(Change.dosesTable, dose));
      expect((await box.waiting()).single.match, dose);
    });
  });

  test('waits for whoever noted it', () async {
    server = unreachable;
    await outbox().save(weight('w1'));
    await pumpEventQueue();
    server = (_) => null;

    user = null;
    await outbox().sendAll();
    user = 'u2';
    await outbox().sendAll();
    expect(sent, isEmpty);
    expect(await outbox().waiting(), isEmpty);

    user = 'u1';
    await outbox().sendAll();
    expect(sent, hasLength(1));
  });

  test('forgets it all when asked to', () async {
    server = unreachable;
    await outbox().save(weight('w1'));
    await pumpEventQueue();
    await outbox().clear();
    expect(count, 0);
    expect(await outbox().waiting(), isEmpty);
  });

  test('does not stumble over what a later version kept', () async {
    SharedPreferences.setMockInitialValues({
      'outbox/u1/00000001-a': jsonEncode({'kind': 'merge', 'table': 'pets'}),
      'outbox/u1/00000002-b': 'not JSON',
      'outbox/u1/00000003-c': jsonEncode(weight('w1').toJson()),
    });
    expect((await outbox().waiting()).single.values['id'], 'w1');
  });

  test('a change reads the same once kept', () {
    final change = Change.renew(
      'vaccinations',
      'v1',
      Vaccination(
        id: 'v2',
        petId: 'p1',
        name: 'Rage',
        dateAdministered: DateTime(2026, 12, 26),
        price: 45.5,
      ).toInsertJson(),
    );
    final json = jsonEncode(change.toJson());
    expect(
      jsonEncode(Change.fromJson(jsonDecode(json) as Map<String, dynamic>)!.toJson()),
      json,
    );
  });
}
