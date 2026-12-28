import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../widgets/ready_sheet.dart';

/// Hands [text] to whichever app the user picks: messages, email…
Future<void> shareText(String text) async {
  Future<void> share({required bool orEmail}) =>
      SharePlus.instance.share(ShareParams(text: text, mailToFallbackEnabled: orEmail));

  if (!kIsWeb) return share(orEmail: true);
  try {
    await share(orEmail: false);
  } catch (error) {
    // Either the tap is too far away, or this browser has nobody to hand it to: most
    // computers don't.
    debugPrint('$error');
    await showReadySheet(
      title: 'Ton message est prêt',
      action: "L'envoyer",
      onTap: () => share(orEmail: true),
      other: (
        label: 'Le copier',
        onTap: () => Clipboard.setData(ClipboardData(text: text)),
      ),
    );
  }
}
