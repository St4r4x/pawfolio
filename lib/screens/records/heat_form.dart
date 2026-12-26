import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../formatting.dart';
import '../../models/heat.dart';
import '../../providers/heats_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/date_field.dart';
import '../../widgets/delete_record_button.dart';
import '../../widgets/notes_field.dart';

class HeatForm extends StatefulWidget {
  const HeatForm({required this.petId, this.existing, super.key});

  final String petId;
  final Heat? existing;

  @override
  State<HeatForm> createState() => _HeatFormState();
}

class _HeatFormState extends State<HeatForm> {
  late final _id = widget.existing?.id ?? const Uuid().v4();
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late DateTime _start = widget.existing?.startedOn ?? DateTime.now();
  late DateTime? _end = widget.existing?.endedOn;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save(ProviderContainer container) async {
    final heat = Heat(
      id: _id,
      petId: widget.petId,
      startedOn: _start,
      endedOn: _end,
      notes: notesOrNull(_notes),
    );
    final repository = container.read(heatsRepositoryProvider);
    await (widget.existing == null ? repository.create(heat) : repository.update(heat));
    container.invalidate(heatsProvider(widget.petId));
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    // Someone of the household may already be a day further, on the other side of the world.
    DateTime atLeastToday(DateTime? date) =>
        date != null && date.isAfter(DateTime.now()) ? date : DateTime.now();
    return AppFormSheet(
      title: existing == null ? 'Nouvelles chaleurs' : 'Modifier les chaleurs',
      petId: widget.petId,
      validate: () => switch (_end) {
        final end? when daysUntil(end, now: _start) < 0 => 'La fin est avant le premier jour.',
        _ => null,
      },
      onSave: _save,
      footer: existing == null
          ? null
          : DeleteRecordButton(
              label: 'Supprimer ces chaleurs',
              deletedMessage: 'Chaleurs supprimées',
              onDelete: (container) => container.read(heatsRepositoryProvider).delete(existing.id),
              onRestore: (container) => container.read(heatsRepositoryProvider).create(existing),
              refreshes: [heatsProvider(widget.petId)],
            ),
      fields: [
        DateField(
          label: 'Premier jour',
          date: _start,
          lastDate: atLeastToday(_start),
          onChanged: (date) => setState(() => _start = date),
        ),
        DateField(
          label: 'Dernier jour (facultatif)',
          date: _end,
          lastDate: atLeastToday(_end),
          onChanged: (date) => setState(() => _end = date),
          onCleared: () => setState(() => _end = null),
        ),
        NotesField(controller: _notes, hint: 'Pertes, comportement, saillie…'),
      ],
    );
  }
}
