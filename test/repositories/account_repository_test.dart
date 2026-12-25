import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:pawfolio/repositories/account_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show StorageException, SupabaseClient;

void main() {
  String session({Map<String, dynamic> metadata = const {}}) => jsonEncode({
    'access_token': 'token',
    'token_type': 'bearer',
    'refresh_token': 'refresh',
    'expires_in': 3600,
    'user': {
      'id': 'u1',
      'aud': 'authenticated',
      'app_metadata': <String, dynamic>{},
      'user_metadata': metadata,
      'created_at': '2026-01-01T00:00:00Z',
    },
  });

  /// Files on the server, as bucket/path.
  late Set<String> files;
  late List<String> requests;
  late bool refuseDeletions;

  setUp(() {
    files = {};
    requests = [];
    refuseDeletions = false;
  });

  Response answer(Request request) {
    final segments = request.url.pathSegments;
    requests.add('${request.method} ${request.url.path}');
    if (segments.contains('list')) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final folder = '${segments.last}/${body['prefix']}/';
      final names = {
        for (final file in files)
          if (file.startsWith(folder)) file.substring(folder.length),
      };
      final entries = [
        for (final name in {for (final name in names) name.split('/').first})
          {'name': name, 'id': names.contains(name) ? 'id-$name' : null},
      ];
      final page = entries.skip(body['offset'] as int).take(body['limit'] as int);
      return Response(jsonEncode(page.toList()), 200, request: request);
    }
    if (request.method == 'DELETE' && segments.contains('storage')) {
      if (refuseDeletions) return Response('{"message":"down"}', 500, request: request);
      final paths = (jsonDecode(request.body) as Map)['prefixes'] as List;
      files.removeAll([for (final path in paths) '${segments.last}/$path']);
      return Response('[]', 200, request: request);
    }
    return Response('', 204, request: request);
  }

  Future<SupabaseClient> connect({Map<String, dynamic> metadata = const {}}) async {
    final client = SupabaseClient(
      'http://localhost',
      'key',
      httpClient: MockClient((request) async => answer(request)),
    );
    addTearDown(client.dispose);
    await client.auth.setInitialSession(session(metadata: metadata));
    return client;
  }

  test('finds the first name on a Google account', () async {
    for (final (metadata, firstName) in [
      ({'full_name': 'Camille Martin'}, 'Camille'),
      ({'full_name': ' Anne-Lise  Martin '}, 'Anne-Lise'),
      ({'full_name': ' '}, null),
      (<String, dynamic>{}, null),
    ]) {
      final client = await connect(metadata: metadata);
      expect(SupabaseAccountRepository(client).googleFirstName, firstName);
    }
  });

  test('deletes every file, then the account, then the session', () async {
    files = {
      'pet-photos/u1/1.jpg',
      'pet-documents/u1/p1/a.pdf',
      // More than the storage API lists at once.
      for (var i = 0; i < 230; i++) 'pet-documents/u1/p2/$i.jpg',
      'pet-documents/u2/p3/someone-else.pdf',
    };
    final client = await connect();

    await SupabaseAccountRepository(client).delete();

    expect(files, {'pet-documents/u2/p3/someone-else.pdf'});
    final deletion = requests.indexOf('POST /rest/v1/rpc/delete_account');
    expect(deletion, greaterThan(requests.lastIndexWhere((it) => it.contains('/storage/'))));
    expect(client.auth.currentSession, isNull);
  });

  test('keeps the account when its files could not be deleted', () async {
    files = {'pet-photos/u1/1.jpg'};
    refuseDeletions = true;
    final client = await connect();

    await expectLater(
      SupabaseAccountRepository(client).delete(),
      throwsA(isA<StorageException>()),
    );

    expect(requests, isNot(contains('POST /rest/v1/rpc/delete_account')));
    expect(client.auth.currentSession, isNotNull);
  });
}
