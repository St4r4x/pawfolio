import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../notices.dart';
import '../notifications/reminder_scheduler.dart';

const _prefsKey = 'notices';

/// When this phone announces reminders. Not shared with the household: everyone
/// has their own hours.
class NoticesNotifier extends AsyncNotifier<Map<NoticeKind, NoticeTimes>> {
  @override
  Future<Map<NoticeKind, NoticeTimes>> build() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = jsonDecode(prefs.getString(_prefsKey) ?? '{}') as Map<String, dynamic>;
    return {
      for (final kind in NoticeKind.values)
        kind: switch (stored[kind.name]) {
          final Map<String, dynamic> times => NoticeTimes.fromJson(times),
          _ => kind.usual,
        },
    };
  }

  Future<void> change(NoticeKind kind, NoticeTimes times) async {
    final notices = {...await future, kind: times};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode({for (final entry in notices.entries) entry.key.name: entry.value.toJson()}),
    );
    state = AsyncData(notices);
  }
}

final noticesProvider = AsyncNotifierProvider<NoticesNotifier, Map<NoticeKind, NoticeTimes>>(
  NoticesNotifier.new,
);

/// Whether the phone lets the app send notifications.
final noticesAllowedProvider = FutureProvider.autoDispose<bool>((ref) async {
  // It is changed in the phone's settings, outside the app.
  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(listener.dispose);
  try {
    return await ref.watch(reminderSchedulerProvider).allowed;
  } on MissingPluginException {
    // Not on Android.
    return true;
  }
});
