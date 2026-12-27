import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prefsKey = 'gestures_known';

/// Whether to say that reminders can be slid and held down: nothing on screen shows it.
/// Until the user has read it, or found out.
class GestureHintNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async =>
      !((await SharedPreferences.getInstance()).getBool(_prefsKey) ?? false);

  Future<void> close() async {
    if (!(state.value ?? true)) return;
    state = const AsyncData(false);
    await (await SharedPreferences.getInstance()).setBool(_prefsKey, true);
  }
}

final gestureHintProvider = AsyncNotifierProvider<GestureHintNotifier, bool>(
  GestureHintNotifier.new,
);
