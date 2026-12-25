import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:pawfolio/screens/auth/signup_screen.dart';
import 'package:pawfolio/supabase_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _user = {
  'id': 'u1',
  'aud': 'authenticated',
  'email': 'test@example.com',
  'app_metadata': <String, dynamic>{},
  'user_metadata': <String, dynamic>{},
  'created_at': '2024-01-01T00:00:00Z',
};

void main() {
  /// Whether the Supabase project asks for the address to be confirmed.
  var confirmsEmails = true;
  final signups = <Request>[];

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:54321',
      publishableKey: 'test-key',
      authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
      httpClient: MockClient((request) async {
        signups.add(request);
        final body = confirmsEmails
            ? _user
            : {
                'access_token': 'token',
                'token_type': 'bearer',
                'expires_in': 3600,
                'refresh_token': 'refresh',
                'user': _user,
              };
        return Response(jsonEncode(body), 200, request: request);
      }),
    );
  });

  Future<void> signUp(WidgetTester tester) async {
    signups.clear();
    final router = GoRouter(
      initialLocation: '/signup',
      routes: [
        GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),
        GoRoute(path: '/login', builder: (_, _) => const Text('page de connexion')),
        GoRoute(path: '/onboarding', builder: (_, _) => const Text('page de bienvenue')),
      ],
    );
    await tester.pumpWidget(ProviderScope(child: MaterialApp.router(routerConfig: router)));
    await tester.enterText(find.byType(TextField).at(0), 'test@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'motdepasse');
    // The Supabase client was created outside the test's fake clock.
    await tester.runAsync(() async {
      await tester.tap(find.text("S'inscrire"));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    Supabase.instance.client.auth.stopAutoRefresh();
  }

  testWidgets('says to check the mailbox when the address must be confirmed', (tester) async {
    confirmsEmails = true;
    await signUp(tester);

    expect(find.text('Vérifie ta boîte mail'), findsOneWidget);
    expect(find.textContaining('test@example.com'), findsOneWidget);
    expect(
      signups.single.url.queryParameters['redirect_to'],
      SupabaseConfig.emailConfirmationRedirect,
    );
    // Read back once the address is confirmed, maybe days later.
    expect((jsonDecode(signups.single.body) as Map)['data'], {'onboarding': 'pending'});

    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(find.text('page de connexion'), findsOneWidget);
  });

  testWidgets('goes on to the welcome page when no confirmation is asked', (tester) async {
    confirmsEmails = false;
    await signUp(tester);

    expect(find.text('page de bienvenue'), findsOneWidget);
  });
}
