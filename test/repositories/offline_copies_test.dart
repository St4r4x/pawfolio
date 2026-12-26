import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:pawfolio/repositories/change.dart';
import 'package:pawfolio/repositories/offline_copies.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

void main() {
  const rex = {'id': 'p1', 'name': 'Rex'};
  const rexy = {'id': 'p1', 'name': 'Rexy'};

  String? user;
  late List<DateTime?> reports;
  late int newer;

  OfflineCopies copies({List<Change> waiting = const []}) => OfflineCopies(
    userId: () => user,
    waiting: () async => waiting,
    onLoaded: reports.add,
    onNewer: () => newer++,
    longest: const Duration(milliseconds: 80),
    patience: const Duration(milliseconds: 40),
    impatience: const Duration(milliseconds: 5),
  );

  Future<Rows> unreachable() async => throw ClientException('Failed host lookup');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    user = 'u1';
    reports = [];
    newer = 0;
  });

  test('shows the last answer when the server is out of reach', () async {
    await copies().load('pets', () async => [rex]);
    expect(reports, [null]);

    // Another launch of the app.
    final rows = await copies().load('pets', unreachable);

    expect(rows, [rex]);
    expect(reports.last!.difference(DateTime.now()).inMinutes, 0);
  });

  test('without a copy, says what went wrong', () async {
    await expectLater(copies().load('pets', unreachable), throwsA(isA<ClientException>()));
    expect(reports, isEmpty);
  });

  test('without a copy, does not wait forever, and catches up later', () async {
    final answer = Completer<Rows>();
    await expectLater(
      copies().load('pets', () => answer.future),
      throwsA(isA<TimeoutException>()),
    );
    expect(newer, 0);

    answer.complete([rex]);
    await pumpEventQueue();
    expect(newer, 1);
  });

  test('an answer that refuses is not hidden behind a copy', () async {
    await copies().load('pets', () async => [rex]);
    await expectLater(
      copies().load('pets', () async => throw const PostgrestException(message: '', code: '42501')),
      throwsA(isA<PostgrestException>()),
    );
  });

  test('a slow answer replaces the copy when it says something else', () async {
    final offline = copies();
    await offline.load('pets', () async => [rex]);

    for (final (late, reloads) in [
      ([rex], 0),
      ([rexy], 1),
    ]) {
      final answer = Completer<Rows>();
      expect(await offline.load('pets', () => answer.future), [rex]);
      expect(reports.last, isNotNull);
      answer.complete(late);
      await pumpEventQueue();
      expect(reports.last, isNull);
      expect(newer, reloads);
    }
    expect(await offline.load('pets', unreachable), [rexy]);
  });

  test('a late failure goes unnoticed', () async {
    final offline = copies();
    await offline.load('pets', () async => [rex]);
    final answer = Completer<Rows>();
    await offline.load('pets', () => answer.future);
    answer.completeError(ClientException('offline'));
    await pumpEventQueue();
    expect(reports.last, isNotNull);
  });

  test('copies belong to an account, and go with it', () async {
    final offline = copies();
    await offline.load('pets', () async => [rex]);

    user = 'u2';
    await expectLater(offline.load('pets', unreachable), throwsA(isA<ClientException>()));

    user = 'u1';
    await offline.clear();
    expect(reports.last, isNull);
    await expectLater(offline.load('pets', unreachable), throwsA(isA<ClientException>()));
  });

  test('an answer that comes after signing out is not kept', () async {
    final answer = Completer<Rows>();
    final loading = copies().load('pets', () => answer.future);
    await pumpEventQueue();
    user = null;
    answer.complete([rex]);
    await loading;
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  test('an unreadable copy counts as none', () async {
    SharedPreferences.setMockInitialValues({'offline_copy/u1/pets': '{"rows":'});
    expect(await copies().load('pets', () async => [rex]), [rex]);
  });

  group('what was noted without a connection', () {
    final renamed = Change.update('pets', {'name': 'Rexou'}, {'id': 'p1'});

    test('shows on the copies, and on answers that do not have it yet', () async {
      final offline = copies(waiting: [renamed]);
      expect((await offline.load('pets', () async => [rex])).single['name'], 'Rexou');
      expect((await offline.load('pets', unreachable)).single['name'], 'Rexou');
      expect(offline.isOffline, isTrue);
      // The copies are what the server said.
      expect(await copies().load('pets', unreachable), [rex]);
    });

    test('joins the copies once the server has heard of it', () async {
      await copies().load('pets', () async => [rex]);
      await copies().load('expenses/p1', () async => []);
      final before = reports.last;
      await copies().made(renamed);
      expect((await copies().load('pets', unreachable)).single['name'], 'Rexou');
      // As old as it was: someone else may have changed something since.
      expect(reports.last!.isBefore(DateTime.now()), isTrue);
      expect(before, isNull);
    });

    test('can be told apart by its record', () async {
      await copies().load('pets', () async => [rex]);
      await copies().load('courses', () async => [
        {'id': 't1', 'name': 'Cardalis'},
      ]);
      expect(await copies().find('pets', 'p1'), rex);
      expect((await copies().find('treatments', 't1'))?['name'], 'Cardalis');
      expect(await copies().find('pets', 't1'), isNull);
      expect(await copies().find('pets', null), isNull);
      user = null;
      expect(await copies().find('pets', 'p1'), isNull);
    });
  });
}
