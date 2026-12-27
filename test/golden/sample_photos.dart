import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_svg/flutter_svg.dart';

// Photos of a made-up dog for its album, drawn here: no real one has to be kept in the
// project. Each shows its portrait somewhere else.

/// Where it was: what is behind it, from the top down, and how large it is.
typedef _Scene = ({List<(Color, double)> bands, void Function(Canvas, Size)? extra, double dog});

Color _c(int value) => Color(0xFF000000 | value);

final _scenes = <String, _Scene>{
  'neige': (
    bands: [(_c(0xBFD3DF), 0.55), (_c(0xEEF3F6), 1)],
    extra: (canvas, size) => _dots(canvas, size, _c(0xFFFFFF), 46, 7),
    dog: 0.8,
  ),
  'plage': (
    bands: [(_c(0xA9D5E8), 0.42), (_c(0x3F92AE), 0.62), (_c(0xEBD3A0), 1)],
    extra: (canvas, size) => canvas.drawCircle(
      Offset(size.width * 0.82, size.height * 0.16),
      size.width * 0.07,
      Paint()..color = _c(0xFFE9A8),
    ),
    dog: 0.72,
  ),
  'foret': (
    bands: [(_c(0xC9DDB4), 0.7), (_c(0x86A35E), 1)],
    extra: _trees,
    dog: 0.66,
  ),
  'automne': (
    bands: [(_c(0xF0D9B5), 0.66), (_c(0xB9773F), 1)],
    extra: (canvas, size) => _dots(canvas, size, _c(0xD2602E), 30, 13),
    dog: 0.78,
  ),
  'salon': (
    bands: [(_c(0xE4DACE), 0.76), (_c(0xA98665), 1)],
    extra: (canvas, size) => canvas.drawRRect(
      RRect.fromLTRBR(
        size.width * 0.04,
        size.height * 0.5,
        size.width * 0.96,
        size.height * 1.1,
        Radius.circular(size.width * 0.08),
      ),
      Paint()..color = _c(0x5F7F86),
    ),
    dog: 0.7,
  ),
  // Smaller, and in the grass.
  'chiot': (
    bands: [(_c(0xBFE0EC), 0.5), (_c(0x9CC46B), 1)],
    extra: (canvas, size) => _dots(canvas, size, _c(0xFFFDF2), 22, 9, from: 0.55),
    dog: 0.5,
  ),
};

void _dots(Canvas canvas, Size size, Color color, int count, double radius, {double from = 0}) {
  final random = Random(4);
  for (var i = 0; i < count; i++) {
    canvas.drawCircle(
      Offset(
        random.nextDouble() * size.width,
        (from + random.nextDouble() * (1 - from)) * size.height,
      ),
      radius * (0.6 + random.nextDouble()),
      Paint()..color = color,
    );
  }
}

void _trees(Canvas canvas, Size size) {
  for (final (x, width) in [(0.06, 0.09), (0.24, 0.05), (0.78, 0.07), (0.92, 0.1)]) {
    canvas.drawRect(
      Rect.fromLTWH(size.width * x, 0, size.width * width, size.height * 0.74),
      Paint()..color = _c(0x6B5241),
    );
  }
}

/// The photo of each scene, by its name, as PNG files.
Future<Map<String, Uint8List>> drawSamplePhotos() async {
  final dog = await vg.loadPicture(const SvgAssetLoader('assets/illustrations/pet_dog.svg'), null);
  return {
    for (final MapEntry(key: name, value: scene) in _scenes.entries)
      name: await _draw(scene, dog.picture, dog.size),
  };
}

Future<Uint8List> _draw(_Scene scene, Picture dog, Size drawn) async {
  const size = Size(800, 800);
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  var top = 0.0;
  for (final (color, bottom) in scene.bands) {
    canvas.drawRect(
      Rect.fromLTRB(0, size.height * top, size.width, size.height * bottom),
      Paint()..color = color,
    );
    top = bottom;
  }
  scene.extra?.call(canvas, size);
  final scale = size.width * scene.dog / drawn.width;
  canvas
    ..translate((size.width - drawn.width * scale) / 2, size.height - drawn.height * scale)
    ..scale(scale)
    ..drawPicture(dog);
  final image = await recorder.endRecording().toImage(size.width.round(), size.height.round());
  final png = await image.toByteData(format: ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}
