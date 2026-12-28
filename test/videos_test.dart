import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/documents.dart';
import 'package:pawfolio/videos.dart';

import 'fake_videos.dart';

void main() {
  late FakeVideos phone;
  late File video;

  setUp(() {
    phone = FakeVideos();
    final folder = Directory.systemTemp.createTempSync('pawfolio');
    addTearDown(() => folder.deleteSync(recursive: true));
    video = File('${folder.path}/video.mp4')..writeAsBytesSync(mp4);
  });

  Future<PickedDocument> ready({int seconds = 20, Duration from = Duration.zero}) =>
      readyVideo(
        phone,
        video.path,
        length: Duration(seconds: seconds),
        from: from,
        onProgress: (_) {},
      );

  Matcher isRefused = throwsA(
    isA<RejectedDocument>().having((error) => error.message, 'message', contains('allégée')),
  );

  test('a video is made lighter, with a picture, and its copy is thrown away', () async {
    final document = await ready(seconds: 90, from: const Duration(seconds: 12));
    expect(document.name, startsWith('Vidéo du '));
    expect(document.kind, DocumentKind.video);
    expect(document.bytes, mp4);
    expect(document.picture, isNotEmpty);
    expect(phone.shrunk, [(video.path, const Duration(seconds: 12))]);
    expect(phone.forgotten, [video.path]);
  });

  test('it does without a picture', () async {
    phone.pictureFailure = StateError('no picture');
    expect((await ready()).picture, isNull);
  });

  test('a phone that cannot do it sends a short one as it is', () async {
    phone.shrinkFailure = UnsupportedError('too old');
    expect((await ready()).bytes, mp4);
    // Phones stop filming a little late.
    expect((await ready(seconds: 31)).bytes, mp4);
    expect(phone.forgotten, hasLength(2));

    await expectLater(ready(seconds: 40), isRefused);
    video.writeAsBytesSync(Uint8List(maxDocumentBytes + 1));
    await expectLater(ready(), isRefused);
    video.writeAsBytesSync([1, 2, 3]);
    await expectLater(ready(), throwsA(isA<RejectedDocument>()));
    expect(phone.forgotten, hasLength(5));
  });
}
