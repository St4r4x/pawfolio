import 'package:flutter/material.dart';

/// The app's own navigator, for what isn't started from a page.
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Asks for one more tap once something is ready. Safari only shares a file, or opens
/// another page, right after a tap: preparing the file takes too long for the first one.
/// Completes once the sheet is closed. [other] is a second way to go about it.
Future<void> showReadySheet({
  required String title,
  required String action,
  required Future<void> Function() onTap,
  ({String label, Future<void> Function() onTap})? other,
}) async {
  final context = rootNavigatorKey.currentContext;
  if (context == null || !context.mounted) return;
  void start(BuildContext sheetContext, Future<void> Function() onTap) {
    // First, while the tap still counts.
    final done = onTap();
    Navigator.of(sheetContext).pop();
    done.catchError((Object error) => debugPrint('$error'));
  }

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
            FilledButton(onPressed: () => start(sheetContext, onTap), child: Text(action)),
            if (other case final other?) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => start(sheetContext, other.onTap),
                child: Text(other.label),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
