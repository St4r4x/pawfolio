import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

import '../widgets/ready_sheet.dart';

typedef SharedFile = ({Uint8List content, String mimeType, String name});

/// Opens the platform's share sheet.
Future<void> shareFile(Uint8List content, String mimeType, String name) =>
    shareFiles([(content: content, mimeType: mimeType, name: name)]);

/// The same, for several files at once. A pet's name can hold anything, a file's can't.
Future<void> shareFiles(List<SharedFile> files) async {
  Future<void> share({required bool orDownload}) => SharePlus.instance.share(
    ShareParams(
      files: [
        for (final file in files) XFile.fromData(file.content, mimeType: file.mimeType),
      ],
      fileNameOverrides: [for (final file in files) safeFileName(file.name)],
      downloadFallbackEnabled: orDownload,
    ),
  );

  if (!kIsWeb) return share(orDownload: true);
  try {
    await share(orDownload: false);
  } catch (error) {
    // Either the tap is too far away, or this browser only knows how to download.
    debugPrint('$error');
    await showReadySheet(
      title: files.length > 1 ? 'Tes fichiers sont prêts' : 'Ton fichier est prêt',
      action: 'Partager ou enregistrer',
      onTap: () => share(orDownload: true),
    );
  }
}

String safeFileName(String name) => name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-');
