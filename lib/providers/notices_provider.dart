import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../notices.dart';
import '../notifications/reminder_scheduler.dart';

const _prefsKey = 'notices';
const _repeatsKey = 'repeats_doses';

/// When this phone announces reminders. Not shared with the household: everyone
/// has their own hours.
class NoticesNotifier extends AsyncNotifier<NoticeChoices> {
  @override
  Future<NoticeChoices> build() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = jsonDecode(prefs.getString(_prefsKey) ?? '{}') as Map<String, dynamic>;
    return NoticeChoices(
      times: {
        for (final kind in NoticeKind.values)
          if (stored[kind.name] case final Map<String, dynamic> times)
            kind: NoticeTimes.fromJson(times),
      },
      repeatsDoses: stored[_repeatsKey] as bool? ?? true,
    );
  }

  Future<void> change(NoticeKind kind, NoticeTimes times) async {
    final now = await future;
    await _keep(
      NoticeChoices(times: {...now.times, kind: times}, repeatsDoses: now.repeatsDoses),
    );
  }

  Future<void> repeatDoses(bool repeats) async =>
      _keep(NoticeChoices(times: (await future).times, repeatsDoses: repeats));

  Future<void> _keep(NoticeChoices notices) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode({
        for (final MapEntry(key: kind, value: times) in notices.times.entries)
          kind.name: times.toJson(),
        _repeatsKey: notices.repeatsDoses,
      }),
    );
    state = AsyncData(notices);
  }
}

final noticesProvider = AsyncNotifierProvider<NoticesNotifier, NoticeChoices>(
  NoticesNotifier.new,
);

const _askedKey = 'notices_asked';

/// Whether to ask the user about notifications now. It is done once, when there is
/// something to announce: before that, there is no telling what the question is about.
class NoticesQuestionNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  /// To be called each time there is something to announce.
  Future<void> raise() async {
    if (state || await ref.read(reminderSchedulerProvider).allowed) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_askedKey) ?? false) return;
    state = true;
  }

  /// This is not the time: the next change, or the next time the app is opened, will do.
  void postpone() => state = false;

  /// The answer matters little here: the reminders page says when there won't be any.
  Future<void> close() async {
    state = false;
    await (await SharedPreferences.getInstance()).setBool(_askedKey, true);
  }
}

final noticesQuestionProvider = NotifierProvider<NoticesQuestionNotifier, bool>(
  NoticesQuestionNotifier.new,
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
