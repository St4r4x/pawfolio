import 'package:flutter/material.dart';

import 'more_details.dart';

/// A form field with its name above it.
class LabeledField extends StatelessWidget {
  const LabeledField({
    required this.label,
    required this.child,
    this.isOptional = false,
    super.key,
  });

  final String label;

  /// Whether it can be left empty, which its name then says, unless what is around it does.
  final bool isOptional;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = isOptional && !MoreDetails.holds(context)
        ? '${this.label} (facultatif)'
        : this.label;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Screen readers get the label with the field itself, below.
        ExcludeSemantics(
          child: Text(
            label,
            style: theme.textTheme.labelMedium!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Semantics(label: label, child: child),
      ],
    );
  }
}
