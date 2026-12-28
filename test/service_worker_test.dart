import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/service_worker.dart';

// What the worker does with these files can only be tried in a browser.

void main() {
  late Directory build;

  setUp(() {
    build = Directory.systemTemp.createTempSync('pawfolio');
    addTearDown(() => build.deleteSync(recursive: true));
    File('web/service_worker.js').copySync('${build.path}/service_worker.js');
    for (final path in [
      'index.html',
      'main.dart.js',
      'version.json',
      'flutter_service_worker.js',
      '.last_build_id',
      'assets/NOTICES',
      'assets/assets/nouveautes.md',
      'canvaskit/canvaskit.js',
      'canvaskit/canvaskit.js.symbols',
      'canvaskit/canvaskit.wasm',
      'canvaskit/skwasm.wasm',
      'canvaskit/chromium/canvaskit.wasm',
      'canvaskit/webparagraph/canvaskit.wasm',
      'videos/videos.js',
    ]) {
      File('${build.path}/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(path);
    }
  });

  test('the web version keeps what it needs to open without a connection', () {
    fillWorker(build);

    final worker = File('${build.path}/service_worker.js').readAsStringSync();
    final files = jsonDecode(
      RegExp('^const FILES = (.*);\$', multiLine: true).firstMatch(worker)![1]!,
    ) as Map<String, dynamic>;
    expect(files.keys, [
      'assets/assets/nouveautes.md',
      'canvaskit/canvaskit.js',
      'canvaskit/canvaskit.wasm',
      'canvaskit/chromium/canvaskit.wasm',
      'index.html',
      'main.dart.js',
      'version.json',
    ]);
    // As browsers want it: printf index.html | openssl dgst -sha256 -binary | base64
    expect(files['index.html'], 'DrVHMEZYgFqteI0yDxC/Hyknl7Xm10Wjv2F1hNoBcFE=');
  });

  test('a new version is told from the last one', () {
    final before = appFiles(build);
    File('${build.path}/main.dart.js').writeAsStringSync('a new version');
    final after = appFiles(build);

    expect(after['main.dart.js'], isNot(before['main.dart.js']));
    expect(after['index.html'], before['index.html']);
  });

  test('is told about its files only once', () {
    fillWorker(build);
    expect(() => fillWorker(build), throwsStateError);
  });
}
