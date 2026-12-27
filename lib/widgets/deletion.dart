import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../error_message.dart';

/// What deleting something takes, and undoing it.
class Deletion {
  const Deletion({
    required this.label,
    required this.done,
    required this.delete,
    required this.restore,
    required this.refreshes,
    this.destructive = true,
  });

  /// What the menu says.
  final String label;

  /// What to say once it is done.
  final String done;

  /// Both receive the app's provider container rather than closing over a
  /// `ref`: undo can happen once the screen that owned the `ref` is gone.
  final Future<void> Function(ProviderContainer container) delete;
  final Future<void> Function(ProviderContainer container) restore;

  /// Providers to reload after deleting, and again after undoing.
  final List<ProviderOrFamily> refreshes;

  /// Whether something is lost, which its color says.
  final bool destructive;

  /// Deletes, then offers to undo. Throws when it can't be deleted.
  Future<void> run(ScaffoldMessengerState messenger, ProviderContainer container) async {
    void refresh() => refreshes.forEach(container.invalidate);

    await delete(container);
    refresh();
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(done),
          duration: const Duration(seconds: 6),
          // Flutter keeps a SnackBar with an action open until dismissed.
          persist: false,
          action: SnackBarAction(
            label: 'Annuler',
            onPressed: () async {
              try {
                await restore(container);
                refresh();
              } catch (error) {
                messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
              }
            },
          ),
        ),
      );
  }
}
