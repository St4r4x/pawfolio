import 'package:flutter/material.dart';

/// The button that stays at the bottom of a page: "Ajouter", on a pet's pages.
class AddBar extends StatelessWidget {
  const AddBar({
    required this.onPressed,
    this.icon = Icons.add,
    this.label = 'Ajouter',
    super.key,
  });

  final VoidCallback? onPressed;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => BottomBar(
    child: FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 22),
      label: Text(label),
    ),
  );
}

/// Where what can be done on a page stays within reach of the thumb.
class BottomBar extends StatelessWidget {
  const BottomBar({required this.child, super.key});

  final Widget child;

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
        child: child,
      ),
    ),
  );
}
