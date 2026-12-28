import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/videos_io.dart';

import 'fake_videos.dart';

/// What the phone says about the videos it makes lighter.
void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const videos = MethodChannel('pawfolio/videos');
  const folders = MethodChannel('plugins.flutter.io/path_provider');
  late Directory folder;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('pawfolio');
    addTearDown(() => folder.deleteSync(recursive: true));
    messenger.setMockMethodCallHandler(folders, (_) async => folder.path);
    addTearDown(() => messenger.setMockMethodCallHandler(folders, null));
    addTearDown(() => messenger.setMockMethodCallHandler(videos, null));
  });

  Future<void> tell(String to, int percent) => messenger.handlePlatformMessage(
    videos.name,
    videos.codec.encodeMethodCall(MethodCall('progress', {'to': to, 'percent': percent})),
    (_) {},
  );

  test('each video is told how much of it is done, until it is over', () async {
    final asked = <Map<Object?, Object?>>[];
    messenger.setMockMethodCallHandler(videos, (call) async {
      final arguments = call.arguments as Map<Object?, Object?>;
      asked.add(arguments);
      final to = arguments['to']! as String;
      await tell(to, 25);
      await tell('another video', 90);
      await tell(to, 100);
      File(to).writeAsBytesSync(mp4);
      return null;
    });
    final phone = PhoneVideos();
    final done = <double>[];
    final from = const Duration(seconds: 12);
    expect(await phone.shrink('/cache/a.mov', from: from, onProgress: done.add), mp4);
    expect(done, [0.25, 1]);
    expect(asked.single, containsPair('start', 12000));
    expect(folder.listSync(), isEmpty);

    await tell(asked.single['to']! as String, 50);
    expect(done, [0.25, 1]);
  });
}
