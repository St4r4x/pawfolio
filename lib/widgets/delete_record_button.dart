import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../error_message.dart';
import 'inline_error.dart';

/// The "Supprimer…" action in a health record's edit sheet: deletes the record,
/// closes the sheet, then offers to undo.
class DeleteRecordButton extends StatefulWidget {
  const DeleteRecordButton({
    required this.label,
    required this.deletedMessage,
    required this.onDelete,
    required this.onRestore,
    required this.refreshes,
    this.destructive = true,
    super.key,
  });

  final String label;
  final String deletedMessage;

  /// Both receive the app's provider container rather than closing over a
  /// `ref`: undo can happen once the screen that owned the `ref` is gone.
  final Future<void> Function(ProviderContainer container) onDelete;
  final Future<void> Function(ProviderContainer container) onRestore;

  /// Providers to reload after deleting, and again after undoing.
  final List<ProviderOrFamily> refreshes;

  /// Whether something is lost, which the color of the button says.
  final bool destructive;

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
    final DeleteRecordButton(:deletedMessage, :onRestore, :refreshes) = widget;

    void refresh() => refreshes.forEach(container.invalidate);

    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await widget.onDelete(container);
    } catch (error) {
      if (mounted) {
        setState(() {
          _deleting = false;
          _error = errorMessage(error);
        });
      }
      return;
    }
    refresh();
    if (mounted) Navigator.of(context).pop();

    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(deletedMessage),
          duration: const Duration(seconds: 6),
          // Flutter keeps a SnackBar with an action open until dismissed.
          persist: false,
          action: SnackBarAction(
            label: 'Annuler',
            onPressed: () async {
              try {
                await onRestore(container);
                refresh();
              } catch (error) {
                messenger.showSnackBar(
                  SnackBar(content: Text(errorMessage(error))),
                );
              }
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_error != null) InlineError(_error!),
        TextButton(
          onPressed: _deleting ? null : _delete,
          style: widget.destructive
              ? TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error)
              : null,
          child: Text(widget.label, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
