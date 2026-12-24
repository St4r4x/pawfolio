import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../formatting.dart';
import '../../../models/weight_entry.dart';
import '../../../providers/weight_entries_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/date_field.dart';
import '../../../widgets/delete_record_button.dart';
import '../../../widgets/labeled_field.dart';

class WeightForm extends ConsumerStatefulWidget {
  const WeightForm({required this.petId, this.existing, super.key});

  final String petId;
  final WeightEntry? existing;

  @override
  ConsumerState<WeightForm> createState() => _WeightFormState();
}

class _WeightFormState extends ConsumerState<WeightForm> {
  late final _weight = TextEditingController(
    text: widget.existing == null ? null : decimal(widget.existing!.weightKg),
  );
  late DateTime _date = widget.existing?.recordedAt ?? DateTime.now();

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  /// Null when the field doesn't hold a weight.
  double? get _weightKg {
    final weight = double.tryParse(_weight.text.trim().replaceAll(',', '.'));
    return weight != null && weight > 0 && weight.isFinite ? weight : null;
  }

  Future<void> _save() async {
    final existing = widget.existing;
    final entry = WeightEntry(
      id: existing?.id ?? '',
      petId: widget.petId,
      weightKg: _weightKg!,
      recordedAt: _date,
    );
    final repository = ref.read(weightEntriesRepositoryProvider);
    await (existing == null ? repository.create(entry) : repository.update(entry));
    ref.invalidate(weightEntriesProvider(widget.petId));
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AppFormSheet(
      title: existing == null ? 'Nouvelle pesée' : 'Modifier la pesée',
      petId: widget.petId,
      validate: () => _weightKg == null ? 'Indique un poids, par exemple 4,2.' : null,
      onSave: _save,
      footer: existing == null
          ? null
          : DeleteRecordButton(
              label: 'Supprimer cette pesée',
              deletedMessage: 'Pesée supprimée',
              onDelete: (container) =>
                  container.read(weightEntriesRepositoryProvider).delete(existing.id),
              onRestore: (container) =>
                  container.read(weightEntriesRepositoryProvider).create(existing),
              refreshes: [weightEntriesProvider(widget.petId)],
            ),
      fields: [
        LabeledField(
          label: 'Poids',
          child: TextField(
            controller: _weight,
            decoration: const InputDecoration(suffixText: 'kg'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ),
        DateField(
          label: 'Pesée le',
          date: _date,
          onChanged: (date) => setState(() => _date = date),
        ),
      ],
    );
  }
}
