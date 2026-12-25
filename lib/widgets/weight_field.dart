import 'package:flutter/material.dart';

import 'labeled_field.dart';

/// Where a weight is typed, in kilograms. See parseWeight for what it accepts.
class WeightField extends StatelessWidget {
  const WeightField({required this.label, required this.controller, super.key});

  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: label,
    child: TextField(
      controller: controller,
      decoration: const InputDecoration(
        suffixText: 'kg',
        // Otherwise "kg" only shows once something is typed.
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
    ),
  );
}
