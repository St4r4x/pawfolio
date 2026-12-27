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

/// The day [photo] was taken, as the camera wrote it. Null for a screenshot, or for a photo
/// that came through a messaging app: they leave nothing of it.
DateTime? photoDay(Uint8List photo) {
  if (photo.length < 4 || photo[0] != 0xFF || photo[1] != 0xD8) return null;
  final data = ByteData.sublistView(photo);
  var position = 2;
  while (position + 4 <= photo.length && photo[position] == 0xFF) {
    final kind = photo[position + 1];
    final end = position + 2 + data.getUint16(position + 2);
    if (kind == _startOfScan || end > photo.length) return null;
    if (kind == _app1) {
      final exif = _Exif.of(ByteData.sublistView(photo, position + 4, end));
      // When it was taken, or else when the file was last changed.
      if (exif?.takenOn ?? exif?.changedOn case final day?) return day;
    }
    position = end;
  }
  return null;
}

/// Before phones had cameras. An older date comes from a camera that was never set, or from a
/// file without one.
const firstPhotoYear = 1995;

/// The day to put on [photo] in an album: the one the camera wrote, or else the one its file
/// was last [modified] on, which is not always known either.
DateTime dayOfPhoto(Uint8List photo, {required DateTime modified, required DateTime now}) {
  final day = photoDay(photo) ?? modified;
  final known = day.year >= firstPhotoYear && !day.isAfter(now) ? day : now;
  return DateTime(known.year, known.month, known.day);
}

/// Which way up the picture is, from 1 to 8, or null when [exif] doesn't say.
int? _orientationIn(ByteData exif) => _Exif.of(exif)?.orientation;

/// What a camera wrote next to a picture. "Exif", two zeros, then a small TIFF file: byte
/// order, 42, and the offset of its first list of entries.
class _Exif {
  _Exif._(this._data, this._order);

  static _Exif? of(ByteData data) =>
      data.lengthInBytes < _tiff + 8 || data.getUint32(0) != 0x45786966
      ? null
      : _Exif._(data, data.getUint16(_tiff) == 0x4949 ? Endian.little : Endian.big);

  /// Offsets are counted from there.
  static const _tiff = 6;

  final ByteData _data;
  final Endian _order;

  int get _main => _tiff + _data.getUint32(_tiff + 4, _order);

  /// Where the entry about [tag] is, in the list that starts at [list]. Each is 12 bytes long:
  /// what it is about, its type, how many values, then the value or where it is.
  int? _entry(int tag, int list) {
    if (list + 2 > _data.lengthInBytes) return null;
    final count = _data.getUint16(list, _order);
    for (var entry = list + 2; entry < list + 2 + count * 12; entry += 12) {
      if (entry + 12 > _data.lengthInBytes) return null;
      if (_data.getUint16(entry, _order) == tag) return entry;
    }
    return null;
  }

  int? get orientation => switch (_entry(0x0112, _main)) {
    final entry? => switch (_data.getUint16(entry + 8, _order)) {
      final value && >= 1 && <= 8 => value,
      _ => null,
    },
    null => null,
  };

  DateTime? get changedOn => _day(0x0132, _main);

  /// In a list of its own, that the first one points to.
  DateTime? get takenOn => switch (_entry(0x8769, _main)) {
    final entry? => _day(0x9003, _tiff + _data.getUint32(entry + 8, _order)),
    null => null,
  };

  /// The day of a date written "2026:12:24 10:30:00". A camera that was never set writes
  /// zeros, or the year it counts from.
  DateTime? _day(int tag, int list) {
    final entry = _entry(tag, list);
    if (entry == null) return null;
    final start = _tiff + _data.getUint32(entry + 8, _order);
    if (start + 10 > _data.lengthInBytes) return null;
    final text = String.fromCharCodes([
      for (var i = 0; i < 10; i++) _data.getUint8(start + i),
    ]);
    final parts = RegExp(r'^(\d{4}):(\d\d):(\d\d)$').firstMatch(text);
    if (parts == null) return null;
    final [year, month, day] = [for (var i = 1; i <= 3; i++) int.parse(parts[i]!)];
    final date = DateTime(year, month, day);
    return year >= firstPhotoYear && date.month == month && date.day == day ? date : null;
  }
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
