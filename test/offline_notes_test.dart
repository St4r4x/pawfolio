import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:pawfolio/date_only.dart';
import 'package:pawfolio/main.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'due_item.dart';
import 'offline_session.dart';

void main() {
  String copy(List<Map<String, Object?>> rows) =>
      jsonEncode({'saved_at': '2026-12-23T18:05:00', 'rows': rows});

  const rex = {'id': 'p1', 'owner_id': 'u1', 'name': 'Rex', 'species': 'dog'};
  final today = dateOnly(inDays(0));
  final course = {
    'id': 't1',
    'pet_id': 'p1',
    'type': 'other',
    'name': 'Cardalis',
    'date_given': today,
    'last_day': today,
    'dose_times': ['00:00:00'],
    'treatment_doses': <Object>[],
  };

  var connected = false;
  final writes = <(String, Object?)>[];

  Future<Response> server(Request request) async {
    if (!connected) throw ClientException('Failed host lookup');
    Response answer(Object? body, [int status = 200]) => Response(
      jsonEncode(body),
      status,
      request: request,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    final path = request.url.pathSegments.last;
    if (request.url.path.contains('/rpc/')) {
      return answer([
        for (final (id, name) in [('u1', 'Camille'), ('u2', 'Alix')])
          {'user_id': id, 'first_name': name},
      ]);
    }
    if (request.method != 'GET') {
      writes.add(('${request.method} $path', jsonDecode(request.body)));
      return switch (path) {
        // Someone else was faster.
        'treatment_doses' => answer(const <Object>[], 201),
        _ => Response('', 201, request: request),
      };
    }
    return answer(switch (path) {
      'pets' when request.url.query.contains('weigh_every') => const <Object>[],
      'pets' => [rex],
      'treatments' => [
        {
          ...course,
          if (writes.isNotEmpty)
            'treatment_doses': [
              {'day': today, 'number': 0, 'given_by': 'u2', 'given_at': '${today}T07:12:00Z'},
            ],
        },
      ],
      'treatment_doses' => {'given_by': 'u2', 'given_at': '${today}T07:12:00Z'},
      _ => const <Object>[],
    });
  }

  setUpAll(
    () => startOffline(
      copies: {
        'offline_copy/u1/pets': copy([rex]),
        'offline_copy/u1/courses': copy([course]),
        'offline_copy/u1/treatments/p1': copy([course]),
        'offline_copy/u1/upcoming_reminders': copy(const []),
        'offline_copy/u1/weighings': copy(const []),
        'offline_copy/u1/care_routines': copy(const []),
      },
      server: server,
    ),
  );

  testWidgets('a dose is noted without a connection, and sent once it is back', (tester) async {
    final container = pawfolioContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const PawfolioApp()),
    );
    Future<void> wait(int seconds) async {
      for (var second = 0; second < seconds; second++) {
        await tester.pump(const Duration(seconds: 1));
      }
    }

    await wait(15);
    await tester.tap(find.text('Rappels').last);
    await wait(2);
    await tester.tap(find.text('Donné').first);
    await wait(2);

    expect(find.text("Cardalis : c'est noté pour Rex."), findsOneWidget);
    expect(find.text('Donné'), findsNothing);
    expect(
      find.text('Hors ligne, 1 note à envoyer\nCarnet du 23 déc. à 18 h 05'),
      findsOneWidget,
    );

    // By itself: nobody asks for it.
    connected = true;
    await wait(65);
    final (request, body) = writes.single;
    expect(request, 'POST treatment_doses');
    expect(body, {
      'treatment_id': 't1',
      'day': today,
      'number': 0,
      'given_by': 'u1',
      'given_at': startsWith(DateTime.now().toUtc().toIso8601String().substring(0, 10)),
    });
    expect(find.textContaining('Hors ligne'), findsNothing);
    expect(find.text('Donné'), findsNothing);

    await tester.tap(find.text('Voir'));
    await wait(1);
    expect(find.textContaining('Cardalis, pour Rex : noté par toi à'), findsOneWidget);
    expect(find.textContaining('et aussi noté par Alix à'), findsOneWidget);
    expect(find.textContaining('appelle ton véto'), findsOneWidget);
    await tester.tap(find.text("C'est vu"));
    await wait(1);
    expect(find.text('Voir'), findsNothing);

    Supabase.instance.client.auth.stopAutoRefresh();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}
