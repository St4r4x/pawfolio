import 'package:flutter/material.dart';

/// A few options, all visible, of which exactly one is selected.
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({
    required this.options,
    required this.value,
    required this.onChanged,
    super.key,
  });

  /// Label of each option, in display order.
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final MapEntry(key: option, value: label) in options.entries)
        ChoiceChip(
          label: Text(label),
          selected: option == value,
          onSelected: (_) => onChanged(option),
        ),
    ],
  );
}
