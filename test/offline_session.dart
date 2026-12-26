import 'dart:convert';

import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The phone the day after the app was last used, without a connection: the
/// session has expired and can't be renewed. One per test file, since the
/// Supabase client is shared by all of the file's tests. [server] answers instead of nobody,
/// for a connection that comes back. The session is then still good: the client would renew
/// it in real time, which stands still in a test.
Future<void> startOffline({
  Map<String, String> copies = const {},
  Future<Response> Function(Request request)? server,
}) async {
  const header = 'eyJhbGciOiJIUzI1NiJ9';
  final expiresAt = server == null ? 1700000000 : 4000000000;
  final claims = base64Url
      .encode(utf8.encode('{"sub":"u1","exp":$expiresAt}'))
      .replaceAll('=', '');
  SharedPreferences.setMockInitialValues({
    'sb-carnet-auth-token': jsonEncode({
      'access_token': '$header.$claims.c2lnbmF0dXJl',
      'token_type': 'bearer',
      'refresh_token': 'refresh',
      'expires_in': 3600,
      'expires_at': expiresAt,
      'user': {
        'id': 'u1',
        'aud': 'authenticated',
        'email': 'camille@example.com',
        'app_metadata': <String, Object?>{},
        'user_metadata': {'first_name': 'Camille', 'onboarding': 'done'},
        'created_at': '2026-01-01T00:00:00Z',
      },
    }),
    ...copies,
  });
  await Supabase.initialize(
    url: 'http://carnet.test',
    publishableKey: 'key',
    httpClient: MockClient(
      server ?? (request) async => throw ClientException('Failed host lookup'),
    ),
  );
}
