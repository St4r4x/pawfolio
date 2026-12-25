import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../calendar.dart';
import '../../formatting.dart';
import '../../models/favorite_vet.dart';
import '../../models/vet_visit.dart';
import '../../notices.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/notices_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/vet_visits_provider.dart';
import '../../reminders.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/date_field.dart';
import '../../widgets/delete_record_button.dart';
import '../../widgets/documents_field.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/notes_field.dart';
import '../vets/widgets/vet_actions.dart';

class VetVisitForm extends ConsumerStatefulWidget {
  const VetVisitForm({required this.petId, this.existing, super.key});

  final String petId;
  final VetVisit? existing;

  @override
  ConsumerState<VetVisitForm> createState() => _VetVisitFormState();
}

class _VetVisitFormState extends ConsumerState<VetVisitForm> {
  // Chosen here rather than by the database, so that documents can point to a
  // record that isn't saved yet.
  late final _id = widget.existing?.id ?? const Uuid().v4();
  late final _documents = DocumentsDraft(
    petId: widget.petId,
    record: (source: ReminderSource.vetVisit, id: _id),
  );
  late final _reason = TextEditingController(text: widget.existing?.reason);
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late DateTime _date = widget.existing?.visitDate ?? DateTime.now();
  late TimeOfDay? _time = widget.existing?.time;
  bool _noCalendar = false;

  /// The favorite vet tapped, once one has been. Null inside means none of them.
  ({String? id})? _chosenVet;

  /// Who the visit is with. For a new one, the user's vet when they have just one.
  FavoriteVet? _vetAmong(List<FavoriteVet> vets) => switch (_chosenVet) {
    (:final id) => vets.where((vet) => vet.id == id).firstOrNull,
    null when widget.existing == null => vets.singleOrNull,
    null => vets.where((vet) => vet.id == widget.existing!.vetId).firstOrNull,
  };

  List<FavoriteVet>? _clinics(List<FavoriteVet>? vets) =>
      vets == null ? null : onePerClinic(vets, keep: widget.existing?.vetId);

  @override
  void dispose() {
    _reason.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save(ProviderContainer container) async {
    final existing = widget.existing;
    final vets = _clinics(container.read(favoriteVetsProvider).value);
    final visit = VetVisit(
      id: _id,
      petId: widget.petId,
      visitDate: _date,
      time: _time,
      reason: _reason.text.trim(),
      notes: notesOrNull(_notes),
      // Left as it was when the favorites couldn't be loaded.
      vetId: vets == null ? existing?.vetId : _vetAmong(vets)?.id,
    );
    // Documents first: if one can't be sent, nothing is saved, and trying again
    // picks up where it stopped.
    await _documents.save(container);
    final repository = container.read(vetVisitsRepositoryProvider);
    await (existing == null ? repository.create(visit) : repository.update(visit));
    container.invalidate(vetVisitsProvider(widget.petId));
    container.invalidate(upcomingRemindersProvider);
  }

  /// Only a saved appointment, as it is in the app: the calendar takes over the
  /// screen, and what was just typed here would be easy to forget.
  Future<void> _addToCalendar(VetVisit visit, FavoriteVet? vet) async {
    final pets = ref.read(petsProvider).value ?? const [];
    final pet = pets.where((pet) => pet.id == widget.petId).firstOrNull;
    var added = false;
    try {
      added = await ref
          .read(phoneCalendarProvider)
          .add(
            visit,
            petName: pet?.name ?? 'Pawfolio',
            place: vet == null ? null : [vet.clinic.name, ?vet.clinic.address].join(', '),
          );
    } catch (error) {
      debugPrint('Could not open the calendar: $error');
    }
    if (mounted) setState(() => _noCalendar = !added);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final vets = _clinics(ref.watch(favoriteVetsProvider).value) ?? const <FavoriteVet>[];
    final vet = _vetAmong(vets);
    const kind = NoticeKind.appointment;
    final notices = ref.watch(noticesProvider).value?[kind] ?? kind.usual;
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
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TimeField(
              label: 'Heure (facultatif)',
              time: _time,
              onChanged: (time) => setState(() => _time = time),
            ),
            if (notices.comingLabel(_date, time: _time) case final label?) NoticeLine(label),
            if (existing != null && daysUntil(existing.visitDate) >= 0)
              TextButton.icon(
                // In line with the notice above.
                style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)),
                onPressed: () => _addToCalendar(
                  existing,
                  vets.where((vet) => vet.id == existing.vetId).firstOrNull,
                ),
                icon: const Icon(Icons.event_outlined, size: 20),
                label: const Text('Ajouter à mon agenda'),
              ),
            // Not a SnackBar: it would be behind this form.
            if (_noCalendar) const InlineError("Aucun agenda ne s'est ouvert sur ce téléphone."),
          ],
        ),
        LabeledField(
          label: 'Vétérinaire (facultatif)',
          child: vets.isEmpty
              ? Text(
                  "Ajoute ton véto en favori dans l'onglet Vétos pour le retrouver ici.",
                  style: Theme.of(context).textTheme.bodySmall,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ChoiceChips(
                      options: {for (final vet in vets) vet.id: vet.clinic.name},
                      value: vet?.id,
                      onChanged: (id) =>
                          setState(() => _chosenVet = (id: id == vet?.id ? null : id)),
                    ),
                    if (vet != null) VetActions(vet.clinic),
                  ],
                ),
        ),
        NotesField(controller: _notes, hint: 'Vétérinaire, conseils, ordonnance…'),
        DocumentsField(_documents),
      ],
    );
  }
}
