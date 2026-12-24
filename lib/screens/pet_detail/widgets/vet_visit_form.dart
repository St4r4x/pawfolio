import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/vet_visit.dart';
import '../../../providers/reminders_provider.dart';
import '../../../providers/vet_visits_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/date_field.dart';
import '../../../widgets/delete_record_button.dart';
import '../../../widgets/labeled_field.dart';
import '../../../widgets/notes_field.dart';

class VetVisitForm extends ConsumerStatefulWidget {
  const VetVisitForm({required this.petId, this.existing, super.key});

  final String petId;
  final VetVisit? existing;

  @override
  ConsumerState<VetVisitForm> createState() => _VetVisitFormState();
}

class _VetVisitFormState extends ConsumerState<VetVisitForm> {
  late final _reason = TextEditingController(text: widget.existing?.reason);
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late DateTime _date = widget.existing?.visitDate ?? DateTime.now();

  @override
  void dispose() {
    _reason.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final existing = widget.existing;
    final visit = VetVisit(
      id: existing?.id ?? '',
      petId: widget.petId,
      visitDate: _date,
      reason: _reason.text.trim(),
      notes: notesOrNull(_notes),
    );
    final repository = ref.read(vetVisitsRepositoryProvider);
    await (existing == null ? repository.create(visit) : repository.update(visit));
    ref.invalidate(vetVisitsProvider(widget.petId));
    ref.invalidate(upcomingRemindersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AppFormSheet(
      title: existing == null ? 'Nouveau rendez-vous' : 'Modifier le rendez-vous',
      petId: widget.petId,
      validate: () => _reason.text.trim().isEmpty ? 'Indique le motif du rendez-vous.' : null,
      onSave: _save,
      footer: existing == null
          ? null
          : DeleteRecordButton(
              label: 'Supprimer ce rendez-vous',
              deletedMessage: 'Rendez-vous supprimé',
              onDelete: (container) =>
                  container.read(vetVisitsRepositoryProvider).delete(existing.id),
              onRestore: (container) =>
                  container.read(vetVisitsRepositoryProvider).create(existing),
              refreshes: [vetVisitsProvider(widget.petId), upcomingRemindersProvider],
            ),
      fields: [
        LabeledField(
          label: 'Motif',
          child: TextField(
            controller: _reason,
            textCapitalization: TextCapitalization.sentences,
          ),
        ),
        DateField(
          label: 'Date',
          date: _date,
          onChanged: (date) => setState(() => _date = date),
        ),
        NotesField(controller: _notes, hint: 'Vétérinaire, conseils, ordonnance…'),
      ],
    );
  }
}
