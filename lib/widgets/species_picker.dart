import 'package:flutter/material.dart';

import '../models/pet.dart';
import 'choice_chips.dart';
import 'labeled_field.dart';

/// Shared by the pet form and onboarding.
class SpeciesPicker extends StatelessWidget {
  const SpeciesPicker({required this.value, required this.onChanged, super.key});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: 'Espèce',
    child: ChoiceChips<String>(
      options: {
        for (final species in const ['dog', 'cat', 'other']) species: speciesLabel(species),
      },
      value: value,
      onChanged: onChanged,
    ),
  );
}
