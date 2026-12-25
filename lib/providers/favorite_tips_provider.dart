import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/tips.dart';

const _prefsKey = 'favorite_tips';

/// The titles of the tips to find again, kept on this phone.
class FavoriteTipsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    _load();
    return const {};
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getStringList(_prefsKey) case final titles?) state = titles.toSet();
  }

  Future<void> toggle(Tip tip) async {
    state = state.contains(tip.title) ? state.difference({tip.title}) : {...state, tip.title};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, state.toList());
  }
}

final favoriteTipsProvider = NotifierProvider<FavoriteTipsNotifier, Set<String>>(
  FavoriteTipsNotifier.new,
);
