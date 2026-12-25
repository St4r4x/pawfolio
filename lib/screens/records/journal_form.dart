import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../formatting.dart';
import '../../models/journal_entry.dart';
import '../../models/pet_document.dart';
import '../../providers/journal_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/date_field.dart';
import '../../widgets/delete_record_button.dart';
import '../../widgets/documents_field.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/notes_field.dart';

class JournalForm extends ConsumerStatefulWidget {
  const JournalForm({required this.petId, this.existing, super.key});

  final String petId;
  final JournalEntry? existing;

  @override
  ConsumerState<JournalForm> createState() => _JournalFormState();
}

class _JournalFormState extends ConsumerState<JournalForm> {
  // Chosen here rather than by the database, so that photos can point to an entry
  // that isn't saved yet.
  late final _id = widget.existing?.id ?? const Uuid().v4();
  late final _photos = DocumentsDraft(
    petId: widget.petId,
    record: (source: DocumentSource.journal, id: _id),
  );
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late Symptom? _symptom = widget.existing?.symptom;
  late DateTime _date = widget.existing?.date ?? DateTime.now();

  /// Now, most often: it is noted as it happens.
  late TimeOfDay? _time = widget.existing == null ? TimeOfDay.now() : widget.existing!.time;
  bool _timeChosen = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  void _setDate(DateTime date) => setState(() {
    // The time it is now says nothing about yesterday.
    if (widget.existing == null && !_timeChosen) {
      _time = daysUntil(date) == 0 ? TimeOfDay.now() : null;
    }
    _date = date;
  });

  String? _problem() => switch (_symptom) {
    null => 'Choisis ce que tu as remarqué.',
    Symptom.other when notesOrNull(_notes) == null => 'Décris ce que tu as remarqué.',
    _ => null,
  };

  Future<void> _save(ProviderContainer container) async {
    final entry = JournalEntry(
      id: _id,
      petId: widget.petId,
      date: _date,
      time: _time,
      symptom: _symptom!,
      notes: notesOrNull(_notes),
    );
    // Photos first: if one can't be sent, nothing is saved, and trying again picks up
    // where it stopped.
    await _photos.save(container);
    final repository = container.read(journalRepositoryProvider);
    await (widget.existing == null ? repository.create(entry) : repository.update(entry));
    container.invalidate(journalProvider(widget.petId));
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AppFormSheet(
      title: existing == null ? 'Noter dans le journal' : 'Modifier le journal',
      petId: widget.petId,
      validate: _problem,
      onSave: _save,
      footer: existing == null
          ? null
          : DeleteRecordButton(
              label: 'Supprimer du journal',
              deletedMessage: 'Supprimé du journal',
              onDelete: (container) => container.read(journalRepositoryProvider).delete(existing.id),
              onRestore: (container) => container.read(journalRepositoryProvider).create(existing),
              refreshes: [journalProvider(widget.petId)],
            ),
      fields: [
        LabeledField(
          label: 'Tu as remarqué',
          child: ChoiceChips<Symptom?>(
            options: {
              for (final symptom in Symptom.values)
                symptom: symptom == Symptom.other ? 'Autre chose' : symptom.label,
            },
            value: _symptom,
            onChanged: (symptom) => setState(() => _symptom = symptom),
          ),
        ),
        NotesField(
          controller: _notes,
          hint: 'Combien de fois, depuis quand, ce qui a changé…',
          isOptional: _symptom != Symptom.other,
        ),
        DateField(
          label: 'Date',
          date: _date,
          // Someone of the household may already be a day further, on the other side of the world.
          lastDate: _date.isAfter(DateTime.now()) ? _date : DateTime.now(),
          onChanged: _setDate,
        ),
        TimeField(
          label: 'Heure (facultatif)',
          time: _time,
          onChanged: (time) => setState(() {
            _time = time;
            _timeChosen = true;
          }),
        ),
        DocumentsField(_photos, label: 'Photos (facultatif)'),
      ],
    );
  }
}
