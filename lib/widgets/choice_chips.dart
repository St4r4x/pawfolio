import 'package:flutter/material.dart';

/// A few options, all visible, of which one is selected, or none as long as
/// [value] isn't one of them.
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

  /// Also called when the selected option is tapped again.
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
