import 'dart:convert';
import 'dart:typed_data';

/// The same video without what the phone wrote next to it: above all where it was filmed,
/// which is often the user's home.
///
/// An MP4, like an iPhone's MOV, is made of boxes inside one another (size, kind, content).
/// Those that describe it are declared empty rather than taken out: the others say how far
/// from the start of the file the pictures are.
Uint8List withoutVideoDetails(Uint8List video) {
  final cleaned = Uint8List.fromList(video);
  for (final movie in _boxes(cleaned, 0, cleaned.length)) {
    if (movie.kind == 'moov') _emptyDetails(cleaned, movie);
  }
  return cleaned;
}

void _emptyDetails(Uint8List video, _Box parent) {
  for (final box in _boxes(video, parent.content, parent.end)) {
    switch (box.kind) {
      case 'udta' || 'meta':
        video
          ..setAll(box.start + 4, ascii.encode('free'))
          ..fillRange(box.content, box.end, 0);
      case 'trak':
        _emptyDetails(video, box);
    }
  }
}

/// Whether [bytes] are a video, rather than one of the photos that come in the same boxes.
bool isVideo(Uint8List bytes) {
  if (bytes.length < 12) return false;
  String at(int start) => latin1.decode(bytes.sublist(start, start + 4));
  return at(4) == 'ftyp' && !const {'heic', 'heix', 'mif1', 'msf1', 'avif'}.contains(at(8));
}

typedef _Box = ({String kind, int start, int content, int end});

Iterable<_Box> _boxes(Uint8List bytes, int start, int end) sync* {
  final data = ByteData.sublistView(bytes);
  while (start + 8 <= end) {
    var size = data.getUint32(start);
    var content = start + 8;
    if (size == 1) {
      if (start + 16 > end) return;
      // Written over eight bytes. Not read at once, which a browser can't do.
      size = data.getUint32(start + 8) * 0x100000000 + data.getUint32(start + 12);
      content = start + 16;
    } else if (size == 0) {
      size = end - start;
    }
    final next = start + size;
    if (next < content || next > end) return;
    yield (
      kind: latin1.decode(bytes.sublist(start + 4, start + 8)),
      start: start,
      content: content,
      end: next,
    );
    start = next;
  }
}
