import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// As wide as a phone's screen: the pet's page shows its photo edge to edge.
const _widest = 1280;

/// The [part] of a [photo], a square in its own pixels, as a JPEG of its own. Nothing is left
/// of what the camera wrote next to the picture.
Future<Uint8List> croppedPhoto(ui.Image photo, ui.Rect part) async {
  final side = max(1, min(part.width.round(), _widest));
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    // What is transparent has no colour in a JPEG, and would come out black.
    ..drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src)
    ..drawImageRect(
      photo,
      part,
      ui.Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  final picture = recorder.endRecording();
  final image = await picture.toImage(side, side);
  try {
    final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return await compute(_jpegOf, (pixels: pixels!, side: side));
  } finally {
    picture.dispose();
    image.dispose();
  }
}

Uint8List _jpegOf(({ByteData pixels, int side}) square) => img.encodeJpg(
  img.Image.fromBytes(
    width: square.side,
    height: square.side,
    bytes: square.pixels.buffer,
    bytesOffset: square.pixels.offsetInBytes,
    numChannels: 4,
  ),
  quality: 85,
);
