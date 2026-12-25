import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:pawfolio/google_accounts.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException, SupabaseClient;

/// Google's side of the phone: picks an account, or fails with [refusal].
class _FakeGoogle extends GoogleSignInPlatform {
  GoogleSignInException? refusal;
  final setUps = <InitParameters>[];

  @override
  Future<void> init(InitParameters params) async => setUps.add(params);

  @override
  Future<AuthenticationResults> authenticate(AuthenticateParameters params) async {
    if (refusal case final refusal?) throw refusal;
    return const AuthenticationResults(
      user: GoogleSignInUserData(email: 'camille@example.com', id: 'g1'),
      authenticationTokens: AuthenticationTokenData(idToken: 'google-id-token'),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('$invocation');
}

void main() {
  late _FakeGoogle google;
  late List<Request> requests;
  late Response Function(Request request) answer;
  late GoogleAccounts accounts;
  late SupabaseClient client;

  setUp(() {
    GoogleSignInPlatform.instance = google = _FakeGoogle();
    requests = [];
    answer = (request) => Response(
      jsonEncode({
        'access_token': 'token',
        'token_type': 'bearer',
        'refresh_token': 'refresh',
        'expires_in': 3600,
        'user': {
          'id': 'u1',
          'aud': 'authenticated',
          'app_metadata': {'provider': 'google'},
          'user_metadata': {'full_name': 'Camille Martin'},
          'created_at': '2026-01-01T00:00:00Z',
        },
      }),
      200,
      request: request,
    );
    client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async {
        requests.add(request);
        return answer(request);
      }),
    );
    addTearDown(client.dispose);
    accounts = PhoneGoogleAccounts(client.auth, clientId: 'web-client');
  });

  test('opens a session with the account that was picked', () async {
    await accounts.signIn();

    expect(google.setUps.single.serverClientId, 'web-client');
    expect(requests.single.url.queryParameters['grant_type'], 'id_token');
    final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(body['provider'], 'google');
    expect(body['id_token'], 'google-id-token');
    expect(client.auth.currentUser?.id, 'u1');
  });

  test('sets Google up only once', () async {
    await accounts.signIn();
    await accounts.signIn();
    expect(google.setUps, hasLength(1));
  });

  test('does nothing when the user changes their mind', () async {
    google.refusal = const GoogleSignInException(
      code: GoogleSignInExceptionCode.canceled,
      description: 'activity is cancelled by the user.',
    );
    await accounts.signIn();
    expect(requests, isEmpty);
    expect(client.auth.currentUser, isNull);
  });

  test('tells a refusal that Google calls canceled from a change of mind', () async {
    google.refusal = const GoogleSignInException(
      code: GoogleSignInExceptionCode.canceled,
      description: '[16] Account reauth failed.',
    );
    await expectLater(accounts.signIn(), throwsA(isA<GoogleSignInException>()));
  });

  test('lets what Supabase refuses through', () async {
    answer = (request) => Response(
      '{"code":400,"error_code":"validation_failed","msg":"Unacceptable audience in id_token"}',
      400,
      request: request,
    );
    await expectLater(accounts.signIn(), throwsA(isA<AuthException>()));
    expect(client.auth.currentUser, isNull);
  });
}
