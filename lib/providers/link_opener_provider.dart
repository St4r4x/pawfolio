import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Hands a link to the phone: the dialer, the maps app, a PDF reader… Throws
/// when nothing can open it.
typedef LinkOpener = Future<void> Function(Uri link);

final linkOpenerProvider = Provider<LinkOpener>(
  (ref) => (link) async {
    if (!await launchUrl(link, mode: LaunchMode.externalApplication)) {
      throw StateError('Nothing opens ${link.scheme} links');
    }
  },
);
