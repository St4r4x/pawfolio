import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Opens the platform's share sheet. A pet's name can hold anything, a file's
/// can't.
Future<void> shareFile(Uint8List content, String mimeType, String name) =>
    SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(content, mimeType: mimeType)],
        fileNameOverrides: [safeFileName(name)],
      ),
    );

String safeFileName(String name) => name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-');
