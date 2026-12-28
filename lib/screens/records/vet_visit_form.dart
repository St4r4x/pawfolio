import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../browser.dart';
import '../../calendar.dart';
import '../../formatting.dart';
import '../../models/favorite_vet.dart';
import '../../models/pet_document.dart';
import '../../models/vet_visit.dart';
import '../../notices.dart';
import '../../providers/calendar_feed_provider.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/notices_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/vet_visits_provider.dart';
import '../../providers/visit_follow_up_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/date_field.dart';
import '../../widgets/documents_field.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/more_details.dart';
import '../../widgets/notes_field.dart';
import '../../widgets/price_field.dart';
import '../../widgets/vet_field.dart';
import 'record_deletion.dart';

class VetVisitForm extends ConsumerStatefulWidget {
  const VetVisitForm({required this.petId, this.existing, this.reason, super.key})
    : assert(existing == null || reason == null);

  final String petId;
  final VetVisit? existing;

  /// What a new one is for, when that is known already.
  final String? reason;

  @override
  ConsumerState<VetVisitForm> createState() => _VetVisitFormState();
}

class _VetVisitFormState extends ConsumerState<VetVisitForm> {
  // Chosen here rather than by the database, so that documents can point to a
  // record that isn't saved yet.
  late final _id = widget.existing?.id ?? const Uuid().v4();
  late final _documents = DocumentsDraft(
    petId: widget.petId,
    record: (source: DocumentSource.vetVisit, id: _id),
  );
  late final _reason = TextEditingController(text: widget.existing?.reason ?? widget.reason);
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late final _price = PriceField.controllerFor(widget.existing?.price);
  late final _refund = PriceField.controllerFor(widget.existing?.reimbursed);
  late final _vet = switch (widget.existing) {
    VetVisit(:final vetId) => VetChoice.of(vetId),
    null => VetChoice.suggested(),
  };
  late DateTime _date = widget.existing?.visitDate ?? DateTime.now();
  late TimeOfDay? _time = widget.existing?.time;
  bool _noCalendar = false;

  @override
  void dispose() {
    _reason.dispose();
    _notes.dispose();
    _price.dispose();
    _refund.dispose();
    super.dispose();
  }

  Future<void> _save(ProviderContainer container) async {
    final existing = widget.existing;
    final visit = VetVisit(
      id: _id,
      petId: widget.petId,
      visitDate: _date,
      time: _time,
      reason: _reason.text.trim(),
      notes: notesOrNull(_notes),
      vetId: _vet.idAmong(container.read(favoriteVetsProvider).value),
      price: parsePrice(_price.text),
      reimbursed: PriceField.refundOf(_price, _refund),
    );
    // Documents first: if one can't be sent, nothing is saved, and trying again
    // picks up where it stopped.
    await _documents.save(container);
    final repository = container.read(vetVisitsRepositoryProvider);
    await (existing == null ? repository.create(visit) : repository.update(visit));
    // Once over, it has just been told about: the home screen has nothing left to ask.
    if (visit.isOver()) await container.read(settledVisitsProvider.notifier).add(visit.id);
    container.invalidate(vetVisitsProvider(widget.petId));
    container.invalidate(upcomingRemindersProvider);
  }

  String? _problem() {
    if (_reason.text.trim().isEmpty) return 'Indique le motif du rendez-vous.';
    return PriceField.problemWith(_price, refund: _refund);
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
    final vets = ref.watch(favoriteVetsProvider).value ?? const <FavoriteVet>[];
    const kind = NoticeKind.appointment;
    final notices = (ref.watch(noticesProvider).value ?? const NoticeChoices())[kind];
    final isOver = isAppointmentOver(_date, _time);
    return AppFormSheet(
      title: existing == null ? 'Nouveau rendez-vous' : 'Modifier le rendez-vous',
      petId: widget.petId,
      validate: _problem,
      onSave: _save,
      deletion: existing == null ? null : recordDeletion(existing),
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
              label: 'Heure',
              isOptional: true,
              time: _time,
              onChanged: (time) => setState(() => _time = time),
            ),
            if (ref.watch(remindersAnnouncedProvider))
              if (notices.comingLabel(_date, time: _time) case final label?) NoticeLine(label),
            // A browser can't open a new event: there, the calendar follows every reminder.
            if (existing != null && !existing.isOver() && ref.watch(browserProvider) == null)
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
        VetField(_vet, withActions: true),
        MoreDetails(
          summary: isOver
              ? 'notes, prix, documents'
              : 'questions pour le véto, prix, documents',
          // Once over, that is what is left to write down.
          isOpen: existing != null || isOver,
          children: [
            // The same notes before and after: the answers go below the questions.
            if (isOver)
              NotesField(controller: _notes, hint: 'Conseils, ordonnance…')
            else
              NotesField(
                controller: _notes,
                label: 'À demander au véto',
                hint: "Une question par ligne, et ce qu'il ne faut pas oublier",
              ),
            PriceField(_price, refund: existing == null ? null : _refund),
            DocumentsField(_documents),
          ],
        ),
      ],
    );
  }
}
