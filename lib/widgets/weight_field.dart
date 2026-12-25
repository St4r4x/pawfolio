import 'package:flutter/material.dart';

import '../weights.dart';
import 'labeled_field.dart';

/// Where a weight is typed. See [WeightUnit.parse] for what it accepts.
class WeightField extends StatelessWidget {
  const WeightField({required this.label, required this.unit, required this.controller, super.key});

  final String label;
  final WeightUnit unit;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: label,
    child: TextField(
      controller: controller,
      decoration: InputDecoration(
        suffixText: unit.symbol,
        // Otherwise the unit only shows once something is typed.
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
    ),
  );
}
