import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../formatting.dart';
import '../../models/expense.dart';
import '../../providers/expenses_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/date_field.dart';
import '../../widgets/delete_record_button.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/price_field.dart';

class ExpenseForm extends StatefulWidget {
  const ExpenseForm({required this.petId, this.existing, super.key});

  final String petId;
  final Expense? existing;

  @override
  State<ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<ExpenseForm> {
  late final _id = widget.existing?.id ?? const Uuid().v4();
  late final _price = PriceField.controllerFor(widget.existing?.price);
  late final _label = TextEditingController(text: widget.existing?.label);

  /// Food, most often.
  late ExpenseKind _kind = widget.existing?.kind ?? ExpenseKind.food;
  late DateTime _date = widget.existing?.date ?? DateTime.now();

  @override
  void dispose() {
    _price.dispose();
    _label.dispose();
    super.dispose();
  }

  String? _problem() => switch (parsePrice(_price.text)) {
    null when _price.text.trim().isNotEmpty => PriceField.problemWith(_price),
    null || 0 => 'Indique le prix.',
    _ when _kind == ExpenseKind.other && _label.text.trim().isEmpty => 'Indique ce que c\'est.',
    _ => null,
  };

  Future<void> _save(ProviderContainer container) async {
    final label = _label.text.trim();
    final expense = Expense(
      id: _id,
      petId: widget.petId,
      date: _date,
      kind: _kind,
      price: parsePrice(_price.text)!,
      label: label.isEmpty ? null : label,
    );
    final repository = container.read(expensesRepositoryProvider);
    await (widget.existing == null ? repository.create(expense) : repository.update(expense));
    container.invalidate(expensesProvider(widget.petId));
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final isOther = _kind == ExpenseKind.other;
    return AppFormSheet(
      title: existing == null ? 'Nouvelle dépense' : 'Modifier la dépense',
      petId: widget.petId,
      validate: _problem,
      onSave: _save,
      footer: existing == null
          ? null
          : DeleteRecordButton(
              label: 'Supprimer cette dépense',
              deletedMessage: 'Dépense supprimée',
              onDelete: (container) =>
                  container.read(expensesRepositoryProvider).delete(existing.id),
              onRestore: (container) => container.read(expensesRepositoryProvider).create(existing),
              refreshes: [expensesProvider(widget.petId)],
            ),
      fields: [
        LabeledField(
          label: 'Pour quoi',
          child: ChoiceChips(
            options: {
              for (final kind in ExpenseKind.choices)
                kind: kind == ExpenseKind.other ? 'Autre chose' : kind.label,
            },
            value: _kind,
            onChanged: (kind) => setState(() => _kind = kind),
          ),
        ),
        PriceField(_price, label: 'Prix'),
        LabeledField(
          label: isOther ? "Ce que c'est" : 'Détail (facultatif)',
          child: TextField(
            controller: _label,
            decoration: InputDecoration(
              hintText: switch (_kind) {
                ExpenseKind.food => 'Croquettes 12 kg',
                ExpenseKind.gear => 'Laisse, panier…',
                _ => null,
              },
            ),
            textCapitalization: TextCapitalization.sentences,
          ),
        ),
        DateField(
          label: 'Date',
          date: _date,
          // Someone of the household may already be a day further, on the other side of the world.
          lastDate: _date.isAfter(DateTime.now()) ? _date : DateTime.now(),
          onChanged: (date) => setState(() => _date = date),
        ),
        if (existing == null)
          const NoticeLine(
            "Un rendez-vous, un vaccin ou un traitement a déjà son prix sur sa fiche : il compte "
            'aussi ici.',
            icon: Icons.info_outline,
          ),
      ],
    );
  }
}
