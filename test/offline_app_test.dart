import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/main.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'offline_session.dart';

void main() {
  String copy(List<Map<String, Object?>> rows) =>
      jsonEncode({'saved_at': '2026-12-23T18:05:00', 'rows': rows});

  setUpAll(
    () => startOffline(
      copies: {
        'offline_copy/u1/pets': copy([
          {'id': 'p1', 'owner_id': 'u1', 'name': 'Rex', 'species': 'dog'},
        ]),
        'offline_copy/u1/upcoming_reminders': copy([
          {
            'pet_id': 'p1',
            'label': 'Rage',
            'due_date': '2026-01-01',
            'source': 'vaccination',
            'record_id': 'v1',
          },
        ]),
      },
    ),
  );

  testWidgets('shows the record as it was, and says so', (tester) async {
    final container = pawfolioContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const PawfolioApp()),
    );
    for (var second = 0; second < 15; second++) {
      await tester.pump(const Duration(seconds: 1));
    }

    expect(find.text('Rex'), findsWidgets);
    expect(find.textContaining('Rage'), findsWidgets);
    expect(find.text('Hors ligne\nCarnet du 23 déc. à 18 h 05'), findsOneWidget);
    expect(find.text('Se connecter'), findsNothing);

    // The home screen has no bar to say how the time and the battery show: it must not
    // keep the white icons of a pet's page, over its photo.
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    tester.binding.scheduleFrame();
    await tester.pump();
    // ignore: invalid_use_of_visible_for_testing_member
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);

    // Stops the client from trying again.
    Supabase.instance.client.auth.stopAutoRefresh();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}
