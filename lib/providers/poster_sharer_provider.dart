import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../export/share_file.dart';

/// Hands the picture of a poster to whichever app the user picks.
typedef PosterSharer = Future<void> Function(Uint8List png, String petName);

final posterSharerProvider = Provider<PosterSharer>(
  (ref) =>
      (png, petName) => shareFile(png, 'image/png', '$petName, perdu.png'),
);
