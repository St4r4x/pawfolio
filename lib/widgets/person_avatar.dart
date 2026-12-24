import 'package:flutter/material.dart';

/// Someone's initial, in a circle.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({required this.firstName, this.radius = 20, super.key});

  final String? firstName;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.primaryContainer,
      foregroundColor: colors.onPrimaryContainer,
      child: switch (firstName) {
        null => const Icon(Icons.person_outline),
        final name => ExcludeSemantics(
          child: Text(
            name.characters.first.toUpperCase(),
            // A picture made of a letter: it doesn't grow with the text.
            textScaler: TextScaler.noScaling,
            style: theme.textTheme.titleLarge!.copyWith(
              color: colors.onPrimaryContainer,
              fontSize: radius * 0.8,
            ),
          ),
        ),
      },
    );
  }
}
