import 'package:flutter/material.dart';

import '../formatting.dart';
import 'labeled_field.dart';

/// Where a price is typed, in euros. See [parsePrice] for what it accepts.
class PriceField extends StatelessWidget {
  const PriceField(this.controller, {this.refund, this.isOptional = true, super.key});

  final TextEditingController controller;

  /// How much of it the insurance gave back. That comes weeks later: null for something that
  /// is only being noted, which has no field for it.
  final TextEditingController? refund;
  final bool isOptional;

  /// What the field starts from.
  static TextEditingController controllerFor(double? price) =>
      TextEditingController(text: price == null ? null : priceLabel(price, unit: false));

  /// What is wrong with what was typed, or null. Nothing at all is fine.
  static String? problemWith(TextEditingController controller, {TextEditingController? refund}) {
    final price = parsePrice(controller.text);
    if (controller.text.trim().isNotEmpty && price == null) {
      return 'Vérifie le prix, par exemple 45,50.';
    }
    if (refund == null || !_isPaid(controller) || refund.text.trim().isEmpty) return null;
    return switch (parsePrice(refund.text)) {
      null => 'Vérifie le remboursement, par exemple 30.',
      final given when given > price! => 'Le remboursement dépasse le prix.',
      _ => null,
    };
  }

  /// The [refund] to save. None without a price, which is all there is to give back.
  static double? refundOf(TextEditingController controller, TextEditingController refund) =>
      _isPaid(controller) ? parsePrice(refund.text) : null;

  static bool _isPaid(TextEditingController controller) => (parsePrice(controller.text) ?? 0) > 0;

  @override
  Widget build(BuildContext context) {
    final refund = this.refund;
    final price = LabeledField(
      label: 'Prix',
      isOptional: isOptional,
      child: _EuroField(controller),
    );
    if (refund == null) return price;
    return ListenableBuilder(
      listenable: controller,
      child: price,
      builder: (_, price) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        // As in the rest of a form.
        spacing: 18,
        children: [
          price!,
          if (_isPaid(controller))
            LabeledField(
              label: "Remboursé par l'assurance",
              isOptional: true,
              child: _EuroField(refund),
            ),
        ],
      ),
    );
  }
}

class _EuroField extends StatelessWidget {
  const _EuroField(this.controller);

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    decoration: const InputDecoration(
      suffixText: '€',
      // Otherwise "€" only shows once something is typed.
      floatingLabelBehavior: FloatingLabelBehavior.always,
    ),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
  );
}
