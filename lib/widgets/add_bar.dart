import 'package:flutter/material.dart';

/// The "Ajouter" button that stays at the bottom of a pet's pages.
class AddBar extends StatelessWidget {
  const AddBar({required this.onPressed, super.key});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainer,
      border: Border(top: Divider.createBorderSide(context)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.add, size: 22),
          label: const Text('Ajouter'),
        ),
      ),
    ),
  );
}
