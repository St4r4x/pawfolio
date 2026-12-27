import 'package:flutter/material.dart';

import '../data/breeds.dart';
import 'labeled_field.dart';

/// A pet's breed, with the usual ones of its [species] as you type. Shared by the pet
/// form and onboarding.
class BreedField extends StatefulWidget {
  const BreedField({required this.controller, required this.species, super.key});

  final TextEditingController controller;
  final String species;

  @override
  State<BreedField> createState() => _BreedFieldState();
}

class _BreedFieldState extends State<BreedField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LabeledField(
    label: breedQuestion(widget.species),
    isOptional: true,
    child: Autocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focus,
      optionsBuilder: (value) {
        final query = value.text.toLowerCase();
        return breedsForSpecies(
          widget.species,
        ).where((breed) => breed.toLowerCase().contains(query));
      },
      fieldViewBuilder: (context, controller, focusNode, _) => TextField(
        controller: controller,
        focusNode: focusNode,
        textCapitalization: TextCapitalization.words,
      ),
    ),
  );
}
