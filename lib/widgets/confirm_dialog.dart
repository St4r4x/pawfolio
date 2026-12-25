import 'package:flutter/material.dart';

/// Asks before something with consequences. Returns whether to go ahead.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String action = 'Supprimer',
  bool destructive = true,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Annuler'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: destructive
              ? TextButton.styleFrom(foregroundColor: Theme.of(dialogContext).colorScheme.error)
              : null,
          child: Text(action),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
