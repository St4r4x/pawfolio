import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme.dart';
import 'large_text.dart';

/// Opens the page to call for help from. In a corner, but always with its name, and in the red
/// that only a call for help has: nobody should have to look for it that day, nor guess what an
/// icon means.
class EmergencyButton extends StatelessWidget {
  const EmergencyButton({this.onPressed, super.key});

  /// In place of opening that page.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: emergencyRed,
        foregroundColor: Colors.white,
        // Its touch area stays 48 high.
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: const StadiumBorder(),
      ),
      onPressed: onPressed ?? () => context.push('/urgence'),
      icon: usesLargeText(context) ? null : const Icon(Icons.emergency_outlined, size: 18),
      label: const Text('Urgence'),
    );
  }
}
