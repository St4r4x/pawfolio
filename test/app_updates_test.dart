import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pawfolio/app_updates.dart';

const _apk = 'https://github.com/someone/pawfolio/releases/download/build-120/pawfolio.apk';

const _release =
    '{"tag_name":"build-120","name":"Pawfolio 1.6.0",'
    // As CI writes it: from assets/nouveautes.md, then what GitHub adds.
    r'"body":"- **Un journal** : note tout.\r\n- **Urgence** : au même endroit.\r\n\r\n'
    r"## What's Changed\r\n* **Add** a journal by @someone in https://github.com/pull/1"
    '","assets":['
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
    final update = await _updates(_release).newerThan(119);
    expect(update?.download, Uri.parse(_apk));
    expect(update?.about.version, '1.6.0');
    expect(update?.about.news, [
      (title: 'Un journal', text: 'Note tout.'),
      (title: 'Urgence', text: 'Au même endroit.'),
    ]);
  });

  test('offers it all the same when it says nothing of itself', () async {
    final update = await _updates(
      '{"tag_name":"build-120","body":null,'
      '"assets":[{"name":"pawfolio.apk","browser_download_url":"$_apk"}]}',
    ).newerThan(119);
    expect(update?.download, Uri.parse(_apk));
    expect(update?.about.news, isEmpty);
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
