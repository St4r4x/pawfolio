import 'package:flutter/material.dart';

/// The app's own navigator, for what isn't started from a page.
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Asks for one more tap once something is ready. Safari only shares a file, or opens
/// another page, right after a tap: preparing the file takes too long for the first one.
/// Completes once the sheet is closed.
Future<void> showReadySheet({
  required String title,
  required String action,
  required Future<void> Function() onTap,
}) async {
  final context = rootNavigatorKey.currentContext;
  if (context == null || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                // First, while the tap still counts.
                final done = onTap();
                Navigator.of(sheetContext).pop();
                done.catchError((Object error) => debugPrint('$error'));
              },
              child: Text(action),
            ),
          ],
        ),
      ),
    ),
  );
}
