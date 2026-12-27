import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pawfolio/photo_details.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 40 by 24, to be turned upright, taken in Lyon with a "Marque" camera.
  final photo = File('test/fixtures/photo_with_location.jpg').readAsBytesSync();

  Future<(int, int, List<int>)> pixels(Uint8List bytes) async {
    final codec = await instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    final data = await image.toByteData();
    return (image.width, image.height, data!.buffer.asUint8List().toList());
  }

  test('removes where a photo was taken, and with what', () {
    expect(latin1.decode(photo), contains('Marque'));

    final cleaned = withoutPhotoDetails(photo);

    expect(latin1.decode(cleaned), isNot(contains('Marque')));
    expect(cleaned.length, lessThan(photo.length));
    // Doing it again changes nothing.
    expect(withoutPhotoDetails(cleaned), cleaned);
  });

  test('leaves the picture as it was, the right way up', () async {
    final (width, height, before) = await pixels(photo);
    final (cleanedWidth, cleanedHeight, after) = await pixels(withoutPhotoDetails(photo));

    expect((width, height), (24, 40));
    expect((cleanedWidth, cleanedHeight), (24, 40));
    expect(after, before);
  });

  test('leaves anything else alone', () {
    for (final bytes in [
      Uint8List(0),
      utf8.encode('%PDF-1.7'),
      // A JPEG cut short.
      Uint8List.sublistView(photo, 0, 60),
    ]) {
      expect(withoutPhotoDetails(bytes), bytes);
    }
  });

  group('the day a photo was taken', () {
    /// As written by a camera, in [taken], and by whatever changed the file since.
    Uint8List dated({String? taken, String? changed}) {
      final image = img.Image(width: 8, height: 8);
      if (changed != null) image.exif.imageIfd['DateTime'] = img.IfdValueAscii(changed);
      if (taken != null) image.exif.exifIfd['DateTimeOriginal'] = img.IfdValueAscii(taken);
      return img.encodeJpg(image);
    }

    test('is the one the camera wrote', () {
      expect(
        photoDay(dated(taken: '2024:07:14 23:59:59', changed: '2026:01:01 10:00:00')),
        DateTime(2024, 7, 14),
      );
      expect(photoDay(dated(changed: '2026:01:01 10:00:00')), DateTime(2026));
    });

    test('is read from the bytes of either kind of processor', () {
      List<int> ascii(String text) => [...latin1.encode(text), 0];
      final photo = Uint8List.fromList([
        ...[0xFF, 0xD8, 0xFF, 0xE1, 0, 78],
        ...ascii('Exif'), 0,
        ...latin1.encode('II'), 42, 0, 8, 0, 0, 0,
        // One entry, that points to the list of the camera, right after.
        ...[1, 0, 0x69, 0x87, 4, 0, 1, 0, 0, 0, 26, 0, 0, 0, 0, 0, 0, 0],
        ...[1, 0, 0x03, 0x90, 2, 0, 20, 0, 0, 0, 44, 0, 0, 0, 0, 0, 0, 0],
        ...ascii('2024:07:14 10:30:00'),
        ...[0, 0, 0xFF, 0xDA, 0, 0],
      ]);
      expect(photoDay(photo), DateTime(2024, 7, 14));
    });

    test('is not known when nothing says so, or when the camera was never set', () {
      for (final bytes in [
        photo,
        Uint8List(0),
        Uint8List.sublistView(photo, 0, 60),
        img.encodePng(img.Image(width: 8, height: 8)),
        dated(),
        dated(taken: '0000:00:00 00:00:00'),
        dated(taken: '1970:01:01 00:00:00'),
        dated(taken: '2024:13:45 00:00:00'),
        dated(taken: 'hier'),
      ]) {
        expect(photoDay(bytes), isNull);
      }
    });

    test('is otherwise the one of its file, or today', () {
      final now = DateTime(2026, 12, 24, 15);
      DateTime day(Uint8List photo, DateTime modified) =>
          dayOfPhoto(photo, modified: modified, now: now);

      expect(day(dated(taken: '2024:07:14 10:30:00'), DateTime(2026, 5)), DateTime(2024, 7, 14));
      expect(day(dated(), DateTime(2026, 5, 2, 18)), DateTime(2026, 5, 2));
      // Browsers that don't know say 1970.
      expect(day(dated(), DateTime(1970)), DateTime(2026, 12, 24));
      expect(day(dated(taken: '2062:07:14 10:30:00'), DateTime(2026)), DateTime(2026, 12, 24));
    });
  });
}
