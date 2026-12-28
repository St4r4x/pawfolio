import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../export/share_file.dart';

/// Hands a picture called [name] to whichever app the user picks.
typedef PictureSharer = Future<void> Function(Uint8List png, String name);

final pictureSharerProvider = Provider<PictureSharer>(
  (ref) =>
      (png, name) => shareFile(png, 'image/png', '$name.png'),
);

/// What the [RepaintBoundary] with this [key] shows, as a PNG twice its size. Null when it is
/// no longer there.
Future<Uint8List?> pictureOf(GlobalKey key) async {
  // With the last letters typed.
  await WidgetsBinding.instance.endOfFrame;
  final drawn = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (drawn == null) return null;
  // Enough to be printed, and light enough to be sent.
  final image = await drawn.toImage(pixelRatio: 2);
  try {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    return png!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
