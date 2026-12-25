import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pawfolio/app_installer.dart';

final _version144 = Uri.parse('https://github.com/pawfolio/releases/download/build-144/pawfolio.apk');
final _version145 = Uri.parse('https://github.com/pawfolio/releases/download/build-145/pawfolio.apk');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory cache;

  /// What the installer was opened on: the content of each file.
  late List<String> installed;
  late int downloads;

  setUp(() {
    cache = Directory.systemTemp.createTempSync('pawfolio');
    addTearDown(() => cache.deleteSync(recursive: true));
    installed = [];
    downloads = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('pawfolio/updates'),
      (call) async {
        expect(call.method, 'install');
        final path = call.arguments as String;
        // Where res/xml/updates.xml lets the installer read, and a name it knows.
        expect(path, startsWith('${cache.path}/updates/'));
        expect(path, endsWith('.apk'));
        installed.add(File(path).readAsStringSync());
        return null;
      },
    );
  });

  AppInstaller installer(Stream<List<int>> Function() body, {int status = 200}) => AppInstaller(
    cache: () async => cache,
    timeout: const Duration(milliseconds: 50),
    client: MockClient.streaming((request, _) async {
      downloads++;
      return http.StreamedResponse(body(), status, contentLength: 8);
    }),
  );

  Stream<List<int>> whole() => Stream.fromIterable(['new '.codeUnits, 'app!'.codeUnits]);

  test('downloads the new version, says how far it is, then opens it', () async {
    final progress = <double>[];
    await installer(whole).install(_version144, onProgress: progress.add);

    expect(progress, [0.5, 1]);
    expect(installed, ['new app!']);
  });

  test('someone who turned back does not download it twice', () async {
    final phone = installer(whole);
    await phone.install(_version144, onProgress: (_) {});
    await phone.install(_version144, onProgress: (_) {});
    expect(downloads, 1);
    expect(installed, hasLength(2));

    // The next one takes its place.
    await phone.install(_version145, onProgress: (_) {});
    expect(downloads, 2);
    expect(Directory('${cache.path}/updates').listSync(), hasLength(1));
  });

  test('never opens a version cut short on the way', () async {
    Stream<List<int>> cut() async* {
      yield 'new '.codeUnits;
      throw const HttpException('Connection closed while receiving data');
    }

    Stream<List<int>> stalled() => (StreamController<List<int>>()..add('new '.codeUnits)).stream;

    for (final body in [cut, stalled]) {
      await expectLater(
        installer(body).install(_version144, onProgress: (_) {}),
        throwsA(isA<Exception>()),
      );
    }
    await expectLater(
      installer(whole, status: 404).install(_version144, onProgress: (_) {}),
      throwsA(isA<http.ClientException>()),
    );
    expect(installed, isEmpty);

    // Trying again starts over.
    await installer(whole).install(_version144, onProgress: (_) {});
    expect(installed, ['new app!']);
  });

  test('gives the space back once installed', () async {
    final phone = installer(whole);
    await phone.clear();
    await phone.install(_version144, onProgress: (_) {});
    await phone.clear();
    expect(cache.listSync(), isEmpty);
  });
}
