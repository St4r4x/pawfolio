import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// As wide as a phone's screen: the pet's page shows its photo edge to edge.
const _widest = 1280;

/// The [part] of a [photo], a square in its own pixels, as a JPEG of its own. Nothing is left
/// of what the camera wrote next to the picture.
Future<Uint8List> croppedPhoto(ui.Image photo, ui.Rect part) {
  final side = max(1, min(part.width.round(), _widest));
  return _jpegOf(photo, part, side, side);
}

/// The same [photo], no more than [longest] pixels in either direction. As it is when it
/// isn't larger, or when nothing here can read it.
Future<Uint8List> shrunkPhoto(Uint8List photo, int longest) async {
  try {
    var fits = false;
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(photo),
      getTargetSize: (width, height) {
        final ratio = longest / max(width, height);
        fits = ratio >= 1;
        return fits
            ? const ui.TargetImageSize()
            : ui.TargetImageSize(
                width: max(1, (width * ratio).round()),
                height: max(1, (height * ratio).round()),
              );
      },
    );
    try {
      if (fits) return photo;
      final image = (await codec.getNextFrame()).image;
      try {
        return await _jpegOf(
          image,
          ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          image.width,
          image.height,
        );
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  } catch (error) {
    debugPrint('Could not make a photo smaller: $error');
    return photo;
  }
}

/// The [part] of a [photo] as a JPEG, [width] pixels by [height].
Future<Uint8List> _jpegOf(ui.Image photo, ui.Rect part, int width, int height) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    // What is transparent has no colour in a JPEG, and would come out black.
    ..drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src)
    ..drawImageRect(
      photo,
      part,
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  try {
    final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return await compute(_encoded, (pixels: pixels!, width: width, height: height));
  } finally {
    picture.dispose();
    image.dispose();
  }
}

Uint8List _encoded(({ByteData pixels, int width, int height}) image) => img.encodeJpg(
  img.Image.fromBytes(
    width: image.width,
    height: image.height,
    bytes: image.pixels.buffer,
    bytesOffset: image.pixels.offsetInBytes,
    numChannels: 4,
  ),
  quality: 85,
);
