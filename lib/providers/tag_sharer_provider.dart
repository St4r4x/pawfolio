import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../export/share_file.dart';

/// Hands a file to whichever app the user picks: an e-mail, a printer, a shop's page.
typedef TagSharer = Future<void> Function(Uint8List content, String mimeType, String name);

final tagSharerProvider = Provider<TagSharer>((ref) => shareFile);
