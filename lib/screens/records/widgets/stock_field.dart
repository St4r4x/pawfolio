import 'package:flutter/material.dart';

import '../../../formatting.dart';
import '../../../stock.dart';
import '../../../widgets/date_field.dart';
import '../../../widgets/labeled_field.dart';

/// Where a number of tablets, doses… is typed. See [parseQuantity] for what it accepts.
class QuantityField extends StatelessWidget {
  const QuantityField({
    required this.label,
    required this.controller,
    required this.unit,
    required this.help,
    this.isOptional = false,
    super.key,
  });

  final String label;
  final bool isOptional;
  final TextEditingController controller;
  final StockUnit unit;

  /// What comes of it, below.
  final String help;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      LabeledField(
        label: label,
        isOptional: isOptional,
        child: TextField(
          controller: controller,
          decoration: InputDecoration(
            suffixText: stockName(unit, parseQuantity(controller.text) ?? 2),
            // Otherwise the unit only shows once something is typed.
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
      ),
      NoticeLine(help, icon: Icons.inventory_2_outlined),
    ],
  );
}

/// How much is left of a treatment, counted in the unit of its [amount].
class StockField extends StatelessWidget {
  const StockField({required this.controller, required this.amount, super.key});

  final TextEditingController controller;

  /// Where the dose is typed: it says what to count.
  final TextEditingController amount;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, amount]),
    builder: (context, _) {
      final unit = stockUnitOf(amount.text);
      return QuantityField(
        label: 'Il en reste',
        isOptional: true,
        controller: controller,
        unit: unit,
        help: controller.text.trim().isEmpty
            ? 'Pour savoir quand en racheter'
            : '${decimal(unit.perDose)} ${stockName(unit, unit.perDose)} de moins à chaque prise '
                  'cochée',
      );
    },
  );
}
