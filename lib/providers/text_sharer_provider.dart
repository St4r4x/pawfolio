import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Hands a text to whichever app the user picks: messages, email…
typedef TextSharer = Future<void> Function(String text);

final textSharerProvider = Provider<TextSharer>(
  (ref) => (text) => SharePlus.instance.share(ShareParams(text: text)),
);
