import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/video_details.dart';

Uint8List _box(String kind, List<int> content) => Uint8List.fromList([
  ..._size(8 + content.length),
  ...ascii.encode(kind),
  ...content,
]);

/// The same, with its size written the long way.
Uint8List _longBox(String kind, List<int> content) => Uint8List.fromList([
  ..._size(1),
  ...ascii.encode(kind),
  ..._size(0),
  ..._size(16 + content.length),
  ...content,
]);

List<int> _size(int size) => (ByteData(4)..setUint32(0, size)).buffer.asUint8List();

void main() {
  final home = latin1.encode('+48.8566+002.3522/');
  final pictures = _box('mdat', [...ascii.encode('udta'), 1, 2, 3]);

  test('where a video was filmed is left out, and the rest stays where it is', () {
    // As an Android phone, then an iPhone, write it.
    for (final kind in ['udta', 'meta']) {
      for (final wrap in [_box, _longBox]) {
        final video = Uint8List.fromList([
          ..._box('ftyp', ascii.encode('isom')),
          ...wrap('moov', [
            ..._box('mvhd', [7, 7]),
            ..._box('trak', [
              ..._box('tkhd', [8]),
              ..._box(kind, home),
            ]),
            ..._box(kind, _box('cxyz', home)),
          ]),
          ...pictures,
        ]);
        final cleaned = withoutVideoDetails(video);
        expect(latin1.decode(video), contains('+48'));
        expect(latin1.decode(cleaned), isNot(contains('+48')));
        expect(cleaned, hasLength(video.length));
        expect(cleaned.sublist(cleaned.length - pictures.length), pictures);
        expect(latin1.decode(cleaned), allOf(contains('mvhd'), contains('tkhd'), contains('free')));
      }
    }
  });

  test('a video that is cut short, or anything else, comes back as is', () {
    for (final bytes in [
      Uint8List(0),
      utf8.encode('%PDF-1.7 and so on'),
      Uint8List.sublistView(_box('moov', _box('udta', home)), 0, 20),
    ]) {
      expect(withoutVideoDetails(bytes), bytes);
    }
  });

  test('a video is told from a photo in the same kind of file', () {
    expect(isVideo(_box('ftyp', ascii.encode('isom0000'))), isTrue);
    expect(isVideo(_box('ftyp', ascii.encode('qt  0000'))), isTrue);
    expect(isVideo(_box('ftyp', ascii.encode('heic0000'))), isFalse);
    expect(isVideo(Uint8List.fromList([0xFF, 0xD8, 0xFF])), isFalse);
  });
}
