import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../export/share_text.dart';

/// Hands a text to whichever app the user picks: messages, email…
typedef TextSharer = Future<void> Function(String text);

final textSharerProvider = Provider<TextSharer>((ref) => shareText);
