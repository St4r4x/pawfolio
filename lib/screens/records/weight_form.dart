import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../models/weight_entry.dart';
import '../../providers/pets_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/weight_entries_provider.dart';
import '../../weights.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/date_field.dart';
import '../../widgets/delete_record_button.dart';
import '../../widgets/weight_field.dart';

class WeightForm extends ConsumerStatefulWidget {
  const WeightForm({required this.petId, this.existing, super.key});

  final String petId;
  final WeightEntry? existing;

  @override
  ConsumerState<WeightForm> createState() => _WeightFormState();
}

class _WeightFormState extends ConsumerState<WeightForm> {
  late final _unit = WeightUnit.of(
    ref.read(petsProvider).value?.where((pet) => pet.id == widget.petId).firstOrNull?.species,
  );
  late final _weight = TextEditingController(
    text: widget.existing == null ? null : _unit.number(widget.existing!.weightKg),
  );
  late DateTime _date = widget.existing?.recordedAt ?? DateTime.now();

  // Kept if saving fails, so trying again doesn't create a second one.
  late final _id = widget.existing?.id ?? const Uuid().v4();

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  Future<void> _save(ProviderContainer container) async {
    final existing = widget.existing;
    final entry = WeightEntry(
      id: _id,
      petId: widget.petId,
      weightKg: _unit.parse(_weight.text)!,
      recordedAt: _date,
    );
    final repository = container.read(weightEntriesRepositoryProvider);
    await (existing == null ? repository.create(entry) : repository.update(entry));
    container.invalidate(weightEntriesProvider(widget.petId));
    // The next weighing counts from the last.
    container.invalidate(upcomingRemindersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AppFormSheet(
      title: existing == null ? 'Nouvelle pesée' : 'Modifier la pesée',
      petId: widget.petId,
      validate: () => _unit.parse(_weight.text) == null ? _unit.hint : null,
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
              refreshes: [weightEntriesProvider(widget.petId), upcomingRemindersProvider],
            ),
      fields: [
        WeightField(label: 'Poids', unit: _unit, controller: _weight),
        DateField(
          label: 'Pesée le',
          date: _date,
          onChanged: (date) => setState(() => _date = date),
        ),
      ],
    );
  }
}
