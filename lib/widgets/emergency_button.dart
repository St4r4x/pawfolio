import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'large_text.dart';

/// Opens the page to call for help from. In a corner, but always with its name: nobody
/// should have to guess what an icon means that day.
class EmergencyButton extends StatelessWidget {
  const EmergencyButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return TextButton.icon(
      style: TextButton.styleFrom(
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
        // Its touch area stays 48 high.
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: const StadiumBorder(),
      ),
      onPressed: () => context.push('/urgence'),
      icon: usesLargeText(context) ? null : const Icon(Icons.emergency_outlined, size: 18),
      label: const Text('Urgence'),
    );
  }
}
