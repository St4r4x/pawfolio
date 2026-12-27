import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What holding the app's icon down offers, by the names shortcuts.xml knows.
enum Shortcut { urgence, peser, ajouter }

/// The other side is MainActivity.kt.
const _channel = MethodChannel('pawfolio/shortcuts');

/// Tells [onChosen] about each one, starting with the one that may just have opened the app.
Future<void> listenToShortcuts(void Function(Shortcut shortcut) onChosen) async {
  void open(String? name) {
    if (Shortcut.values.asNameMap()[name] case final shortcut?) onChosen(shortcut);
  }

  _channel.setMethodCallHandler((call) async {
    if (call.method == 'open') open(call.arguments as String);
  });
  try {
    open(await _channel.invokeMethod<String>('ready'));
  } on MissingPluginException {
    // Not on Android.
  }
}

/// The one to answer, until the home screen does: the user may have to sign in first.
class ShortcutNotifier extends Notifier<Shortcut?> {
  @override
  Shortcut? build() => null;

  void set(Shortcut? shortcut) => state = shortcut;
}

final shortcutProvider = NotifierProvider<ShortcutNotifier, Shortcut?>(ShortcutNotifier.new);
