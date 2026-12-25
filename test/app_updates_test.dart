import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pawfolio/app_updates.dart';

const _apk = 'https://github.com/someone/pawfolio/releases/download/build-120/pawfolio.apk';

const _release =
    '{"tag_name":"build-120","assets":['
    '{"name":"notes.txt","browser_download_url":"https://github.com/notes.txt"},'
    '{"name":"pawfolio.apk","browser_download_url":"$_apk"}]}';

AppUpdates _updates(String body, {int status = 200, String repo = 'someone/pawfolio'}) =>
    AppUpdates(
      repo: repo,
      client: MockClient((request) async {
        expect('${request.url}', 'https://api.github.com/repos/someone/pawfolio/releases/latest');
        return http.Response(body, status);
      }),
    );

void main() {
  test('offers the app of a newer release', () async {
    expect(await _updates(_release).newerThan(119), Uri.parse(_apk));
  });

  test('offers nothing when the app is up to date, or ahead', () async {
    expect(await _updates(_release).newerThan(120), isNull);
    expect(await _updates(_release).newerThan(121), isNull);
  });

  test('stays quiet when it cannot tell', () async {
    expect(await _updates('{"message":"Not Found"}', status: 404).newerThan(1), isNull);
    expect(await _updates('{"tag_name":"v2.0.0","assets":[]}').newerThan(1), isNull);
    expect(await _updates('{"tag_name":"build-120","assets":[]}').newerThan(1), isNull);
    expect(await _updates('<html>').newerThan(1), isNull);
    final offline = AppUpdates(
      repo: 'someone/pawfolio',
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    expect(await offline.newerThan(1), isNull);
  });

  test('asks nothing when the app comes from a store', () async {
    final store = AppUpdates(
      repo: '',
      client: MockClient((_) async => fail('No request was expected')),
    );
    expect(await store.newerThan(1), isNull);
  });
}
