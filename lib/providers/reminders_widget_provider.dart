import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reminders_widget.dart';

final remindersWidgetProvider = Provider((ref) => const RemindersWidget());

/// Whether to offer the widget.
final canAddWidgetProvider = FutureProvider<bool>((ref) async {
  try {
    return await ref.watch(remindersWidgetProvider).canAdd;
  } on MissingPluginException {
    // Not on Android.
    return false;
  } on PlatformException catch (error) {
    debugPrint('Could not ask about the widget: $error');
    return false;
  }
});
