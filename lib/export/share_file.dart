import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

typedef SharedFile = ({Uint8List content, String mimeType, String name});

/// Opens the platform's share sheet.
Future<void> shareFile(Uint8List content, String mimeType, String name) =>
    shareFiles([(content: content, mimeType: mimeType, name: name)]);

/// The same, for several files at once. A pet's name can hold anything, a file's can't.
Future<void> shareFiles(List<SharedFile> files) => SharePlus.instance.share(
  ShareParams(
    files: [
      for (final file in files) XFile.fromData(file.content, mimeType: file.mimeType),
    ],
    fileNameOverrides: [for (final file in files) safeFileName(file.name)],
  ),
);

String safeFileName(String name) => name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-');
