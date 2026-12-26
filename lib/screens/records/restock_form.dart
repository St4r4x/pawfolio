import 'package:flutter/material.dart';

import '../../models/treatment.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/treatments_provider.dart';
import '../../stock.dart';
import '../../widgets/app_form_sheet.dart';
import 'widgets/stock_field.dart';

/// Adds what was bought of a treatment to what is left of it.
class RestockForm extends StatefulWidget {
  const RestockForm(this.treatment, {super.key});

  final Treatment treatment;

  @override
  State<RestockForm> createState() => _RestockFormState();
}

class _RestockFormState extends State<RestockForm> {
  final _bought = TextEditingController();

  @override
  void dispose() {
    _bought.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Treatment(:id, :petId, :name, :amount, :stock) = widget.treatment;
    return AppFormSheet(
      title: '$name racheté',
      petId: petId,
      validate: () => switch (parseQuantity(_bought.text)) {
        null || 0 => 'Indique combien tu en as racheté, par exemple 30.',
        final bought when parseQuantity('${bought + (stock ?? 0)}') == null =>
          'Vérifie le nombre : c\'est beaucoup.',
        _ => null,
      },
      onSave: (container) async {
        await container.read(treatmentsRepositoryProvider).restock(id, parseQuantity(_bought.text)!);
        container
          ..invalidate(treatmentsProvider(petId))
          ..invalidate(upcomingRemindersProvider);
      },
      fields: [
        ListenableBuilder(
          listenable: _bought,
          builder: (context, _) => QuantityField(
            label: "J'en ai racheté",
            controller: _bought,
            unit: stockUnitOf(amount),
            help: switch (parseQuantity(_bought.text)) {
              null || 0 => widget.treatment.stockLabel ?? 'Compte ce que contient la boîte.',
              final bought => 'Ça fera ${quantityLabel(bought + (stock ?? 0), amount)} en tout',
            },
          ),
        ),
      ],
    );
  }
}
