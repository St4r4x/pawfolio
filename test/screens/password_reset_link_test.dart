import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:pawfolio/screens/auth/forgot_password_screen.dart';
import 'package:pawfolio/supabase_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final recoverRequest = Completer<Request>();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:54321',
      publishableKey: 'test-key',
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/recover')) recoverRequest.complete(request);
        final body = request.url.path.endsWith('/token')
            ? {
                'access_token': 'token',
                'token_type': 'bearer',
                'expires_in': 3600,
                'refresh_token': 'refresh',
                'user': {
                  'id': 'u1',
                  'aud': 'authenticated',
                  'app_metadata': <String, dynamic>{},
                  'user_metadata': <String, dynamic>{},
                  'created_at': '2024-01-01T00:00:00Z',
                },
              }
            : <String, dynamic>{};
        return Response(jsonEncode(body), 200, request: request);
      }),
    );
  });

  testWidgets('the reset email links back to the app, which then asks for a new password', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ForgotPasswordScreen()));
    await tester.enterText(find.byType(TextField), 'test@example.com');

    final auth = Supabase.instance.client.auth;
    // The Supabase client was created outside the test's fake clock.
    await tester.runAsync(() async {
      await tester.tap(find.text('Envoyer le lien'));
      final request = await recoverRequest.future.timeout(const Duration(seconds: 5));
      expect(
        request.url.queryParameters['redirect_to'],
        SupabaseConfig.passwordResetRedirect,
      );

      // What supabase_flutter does when Android opens the app from that link.
      final recovery = auth.onAuthStateChange.firstWhere(
        (state) => state.event == AuthChangeEvent.passwordRecovery,
      );
      await auth.getSessionFromUrl(Uri.parse('${SupabaseConfig.passwordResetRedirect}?code=abc'));
      await recovery.timeout(const Duration(seconds: 5));
    });
    auth.stopAutoRefresh();
  });
}
