import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:pawfolio/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The whole app, opened without a connection the day after its last use: the
/// session has expired and can't be renewed.
void main() {
  String copy(List<Map<String, Object?>> rows) =>
      jsonEncode({'saved_at': '2026-12-23T18:05:00', 'rows': rows});

  setUpAll(() async {
    const header = 'eyJhbGciOiJIUzI1NiJ9';
    final claims = base64Url.encode(utf8.encode('{"sub":"u1","exp":1700000000}')).replaceAll('=', '');
    SharedPreferences.setMockInitialValues({
      'sb-carnet-auth-token': jsonEncode({
        'access_token': '$header.$claims.c2lnbmF0dXJl',
        'token_type': 'bearer',
        'refresh_token': 'refresh',
        'expires_in': 3600,
        'expires_at': 1700000000,
        'user': {
          'id': 'u1',
          'aud': 'authenticated',
          'email': 'camille@example.com',
          'app_metadata': <String, Object?>{},
          'user_metadata': {'first_name': 'Camille', 'onboarding': 'done'},
          'created_at': '2026-01-01T00:00:00Z',
        },
      }),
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
    });
    await Supabase.initialize(
      url: 'http://carnet.test',
      publishableKey: 'key',
      httpClient: MockClient((request) async => throw ClientException('Failed host lookup')),
    );
  });

  testWidgets('shows the record as it was, and says so', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: PawfolioApp()));
    for (var second = 0; second < 15; second++) {
      await tester.pump(const Duration(seconds: 1));
    }

    expect(find.text('Rex'), findsWidgets);
    expect(find.textContaining('Rage'), findsWidgets);
    expect(find.text('Hors ligne\nCarnet du 23 déc. à 18 h 05'), findsOneWidget);
    expect(find.text('Se connecter'), findsNothing);

    // Stops the client from trying again.
    Supabase.instance.client.auth.stopAutoRefresh();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}
