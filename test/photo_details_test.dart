import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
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
}
