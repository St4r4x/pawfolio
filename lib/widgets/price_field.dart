import 'package:flutter/material.dart';

import '../formatting.dart';
import 'labeled_field.dart';

/// Where a price is typed, in euros. See [parsePrice] for what it accepts.
class PriceField extends StatelessWidget {
  const PriceField(this.controller, {this.isOptional = true, super.key});

  final TextEditingController controller;
  final bool isOptional;

  /// What the field starts from.
  static TextEditingController controllerFor(double? price) =>
      TextEditingController(text: price == null ? null : priceLabel(price, unit: false));

  /// What is wrong with what was typed, or null. Nothing at all is fine.
  static String? problemWith(TextEditingController controller) =>
      controller.text.trim().isNotEmpty && parsePrice(controller.text) == null
      ? 'Vérifie le prix, par exemple 45,50.'
      : null;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: 'Prix',
    isOptional: isOptional,
    child: TextField(
      controller: controller,
      decoration: const InputDecoration(
        suffixText: '€',
        // Otherwise "€" only shows once something is typed.
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
    ),
  );
}
