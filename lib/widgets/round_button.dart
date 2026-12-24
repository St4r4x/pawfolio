import 'package:flutter/material.dart';

/// A button that stays readable over any picture.
class RoundButton extends StatelessWidget {
  const RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  /// Goes back to the previous page.
  RoundButton.back(BuildContext context, {super.key})
    : icon = Icons.arrow_back,
      tooltip = 'Retour',
      onPressed = (() => Navigator.of(context).maybePop());

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      icon: Icon(icon, size: 22),
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: colors.surfaceContainer,
        foregroundColor: colors.onSurface,
        fixedSize: const Size.square(44),
      ),
      onPressed: onPressed,
    );
  }
}
