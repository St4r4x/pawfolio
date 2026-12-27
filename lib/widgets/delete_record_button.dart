import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../error_message.dart';
import 'inline_error.dart';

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

  /// What the button says.
  final String label;

  /// What to say once it is done.
  final String done;

  /// Both receive the app's provider container rather than closing over a
  /// `ref`: undo can happen once the screen that owned the `ref` is gone.
  final Future<void> Function(ProviderContainer container) delete;
  final Future<void> Function(ProviderContainer container) restore;

  /// Providers to reload after deleting, and again after undoing.
  final List<ProviderOrFamily> refreshes;

  /// Whether something is lost, which the color of the button says.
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

/// The "Supprimer…" action in a health record's edit sheet: does [deletion], and closes the
/// sheet.
class DeleteRecordButton extends StatefulWidget {
  const DeleteRecordButton(this.deletion, {super.key});

  final Deletion deletion;

  @override
  State<DeleteRecordButton> createState() => _DeleteRecordButtonState();
}

class _DeleteRecordButtonState extends State<DeleteRecordButton> {
  bool _deleting = false;
  String? _error;

  Future<void> _delete() async {
    // Looked up before the sheet closes: "Annuler" is still on screen after
    // this widget, and even the pet's page, are gone.
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await widget.deletion.run(messenger, container);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _error = errorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_error != null) InlineError(_error!),
        TextButton(
          onPressed: _deleting ? null : _delete,
          style: widget.deletion.destructive
              ? TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error)
              : null,
          child: Text(widget.deletion.label, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
