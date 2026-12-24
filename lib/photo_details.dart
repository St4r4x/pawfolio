import 'dart:typed_data';

const _app1 = 0xE1;
const _app13 = 0xED;
const _startOfScan = 0xDA;

/// The same JPEG without what the camera wrote next to the picture: above all
/// where it was taken, which is often the user's home. Pet photos can be seen
/// by anyone who has their link.
///
/// Only keeps which way up the picture is, without which it would show on its
/// side. Anything that isn't a JPEG comes back as is.
Uint8List withoutPhotoDetails(Uint8List photo) {
  if (photo.length < 4 || photo[0] != 0xFF || photo[1] != 0xD8) return photo;
  final data = ByteData.sublistView(photo);
  final kept = BytesBuilder();
  var orientation = 1;
  var position = 2;
  // A JPEG is a list of segments (0xFF, kind, length, content), then the picture.
  while (position + 4 <= photo.length && photo[position] == 0xFF) {
    final kind = photo[position + 1];
    if (kind == _startOfScan) break;
    final end = position + 2 + data.getUint16(position + 2);
    if (end > photo.length) return photo;
    if (kind == _app1) {
      orientation = _orientationIn(ByteData.sublistView(photo, position + 4, end)) ?? orientation;
    } else if (kind != _app13) {
      kept.add(Uint8List.sublistView(photo, position, end));
    }
    position = end;
  }
  return Uint8List.fromList([
    ...[0xFF, 0xD8],
    if (orientation != 1) ..._exifWith(orientation),
    ...kept.takeBytes(),
    ...Uint8List.sublistView(photo, position),
  ]);
}

/// Which way up the picture is, from 1 to 8, or null when [exif] doesn't say.
int? _orientationIn(ByteData exif) {
  // "Exif", two zeros, then a small TIFF file: byte order, 42, and the offset of
  // its first list of entries, each 12 bytes long.
  const tiff = 6;
  if (exif.lengthInBytes < tiff + 8 || exif.getUint32(0) != 0x45786966) return null;
  final order = exif.getUint16(tiff) == 0x4949 ? Endian.little : Endian.big;
  final entries = tiff + exif.getUint32(tiff + 4, order);
  if (entries + 2 > exif.lengthInBytes) return null;
  final count = exif.getUint16(entries, order);
  for (var entry = entries + 2; entry < entries + 2 + count * 12; entry += 12) {
    if (entry + 12 > exif.lengthInBytes) return null;
    if (exif.getUint16(entry, order) != 0x0112) continue;
    final value = exif.getUint16(entry + 8, order);
    return value >= 1 && value <= 8 ? value : null;
  }
  return null;
}

/// A segment that says which way up the picture is, and nothing else.
List<int> _exifWith(int orientation) => [
  ...[0xFF, _app1, 0, 34],
  ...'Exif'.codeUnits, 0, 0,
  ...'MM'.codeUnits, 0, 42, 0, 0, 0, 8,
  ...[0, 1],
  ...[0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0],
  ...[0, 0, 0, 0],
];
