import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/vaccines.dart';
import '../../first_year.dart';
import '../../formatting.dart';
import '../../models/pet.dart';
import '../../models/pet_document.dart';
import '../../models/vaccination.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/vaccinations_provider.dart';
import '../../reminders.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/date_field.dart';
import '../../widgets/documents_field.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/more_details.dart';
import '../../widgets/notes_field.dart';
import '../../widgets/price_field.dart';
import '../../widgets/vet_field.dart';
import 'record_deletion.dart';

class VaccinationForm extends ConsumerStatefulWidget {
  const VaccinationForm({required this.petId, this.existing, this.renews, super.key})
    : assert(existing == null || renews == null);

  final String petId;

  /// The record to change, or null for a new one.
  final Vaccination? existing;

  /// The record a new one follows: same vaccine, done today, and due again after
  /// the same interval. Saving settles its reminder.
  final Vaccination? renews;

  @override
  ConsumerState<VaccinationForm> createState() => _VaccinationFormState();
}

class _VaccinationFormState extends ConsumerState<VaccinationForm> {
  // Chosen here rather than by the database, so that documents can point to a
  // record that isn't saved yet.
  late final _id = widget.existing?.id ?? const Uuid().v4();
  late final _documents = DocumentsDraft(
    petId: widget.petId,
    record: (source: DocumentSource.vaccination, id: _id),
  );
  late final _name = TextEditingController(text: (widget.existing ?? widget.renews)?.name);
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late final _price = PriceField.controllerFor(widget.existing?.price);
  late final _refund = PriceField.controllerFor(widget.existing?.reimbursed);
  late final _vet = switch (widget.existing) {
    Vaccination(:final vetId) => VetChoice.of(vetId),
    // The same as last time, most often.
    null => VetChoice.suggested(likely: widget.renews?.vetId),
  };
  late DateTime _date = widget.existing?.dateAdministered ?? DateTime.now();
  late DateTime? _dueDate = widget.existing?.nextDueDate ?? _renewedDueDate();

  DateTime? _renewedDueDate() {
    final renews = widget.renews;
    if (renews == null) return null;
    final Vaccination(:dateAdministered, :nextDueDate) = renews;
    if (_pet case final pet?) {
      final due = dueAfterFirstShots(pet, renews, doneOn: _date);
      if (due != null) return due;
    }
    return nextDueDate == null
        ? null
        : renewedDueDate(given: dateAdministered, due: nextDueDate, doneOn: _date);
  }

  Pet? get _pet => ref
      .read(petsProvider)
      .value
      ?.where((pet) => pet.id == widget.petId)
      .firstOrNull;

  /// When the next dose is due after one given on [date] to a puppy or a kitten.
  ({DateTime date, String why})? _adviceFor(DateTime date) => switch (_pet) {
    final pet? => nextShotAdvice(pet, _name.text, date),
    null => null,
  };

  /// Its reminder moves with it, whether it follows the advice or a usual interval.
  void _moveTo(DateTime date) => setState(() {
    final followsAdvice = DateUtils.isSameDay(_dueDate, _adviceFor(_date)?.date);
    _dueDate =
        (_dueDate != null && followsAdvice ? _adviceFor(date)?.date : null) ??
        shiftDueDate(_dueDate, from: _date, to: date);
    _date = date;
  });

  /// Most vaccines are among a few: one tap instead of a name to type. Only for
  /// a new one, the others have their name already.
  Widget _suggestions() {
    final pet = ref
        .watch(petsProvider)
        .value
        ?.where((pet) => pet.id == widget.petId)
        .firstOrNull;
    final given = ref.watch(vaccinationsProvider(widget.petId)).value ?? const <Vaccination>[];
    final names = suggestedVaccines(pet?.species, given.map((vaccination) => vaccination.name));
    return ListenableBuilder(
      listenable: _name,
      builder: (context, _) => ChoiceChips(
        options: {for (final name in names) name: name},
        value: _name.text.trim(),
        onChanged: (name) => _name.text = name,
      ),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    _price.dispose();
    _refund.dispose();
    super.dispose();
  }

  Future<void> _save(ProviderContainer container) async {
    final existing = widget.existing;
    final vaccination = Vaccination(
      id: _id,
      petId: widget.petId,
      name: _name.text.trim(),
      dateAdministered: _date,
      nextDueDate: _dueDate,
      // Postponed from one due date, not from the next one chosen.
      snoozedUntil: _dueDate == existing?.nextDueDate ? existing?.snoozedUntil : null,
      notes: notesOrNull(_notes),
      vetId: _vet.idAmong(container.read(favoriteVetsProvider).value),
      price: parsePrice(_price.text),
      reimbursed: PriceField.refundOf(_price, _refund),
    );
    // Documents first: if one can't be sent, nothing is saved, and trying again
    // picks up where it stopped.
    await _documents.save(container);
    final repository = container.read(vaccinationsRepositoryProvider);
    await switch ((existing, widget.renews)) {
      (null, null) => repository.create(vaccination),
      (null, final renews?) => repository.renew(renews.id, vaccination),
      _ => repository.update(vaccination),
    };
    container.invalidate(vaccinationsProvider(widget.petId));
    container.invalidate(upcomingRemindersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AppFormSheet(
      title: existing == null ? 'Nouveau vaccin' : 'Modifier le vaccin',
      petId: widget.petId,
      validate: () => _name.text.trim().isEmpty
          ? 'Indique le nom du vaccin.'
          : PriceField.problemWith(_price, refund: _refund),
      onSave: _save,
      deletion: existing == null ? null : recordDeletion(existing),
      fields: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            LabeledField(
              label: 'Nom du vaccin',
              child: TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
            if (existing == null && widget.renews == null) _suggestions(),
          ],
        ),
        DateField(
          label: 'Fait le',
          date: _date,
          onChanged: _moveTo,
        ),
        ListenableBuilder(
          listenable: _name,
          builder: (context, _) => DueDateField(
            from: _date,
            dueDate: _dueDate,
            advice: switch (_adviceFor(_date)) {
              final advice? when daysUntil(advice.date) >= 0 => advice,
              // Nothing to be reminded of: it was years ago, or the doses are copied from its
              // health book.
              _ => null,
            },
            onChanged: (date) => setState(() => _dueDate = date),
          ),
        ),
        VetField(_vet),
        MoreDetails(
          summary: 'prix, notes, documents',
          isOpen: existing != null,
          children: [
            PriceField(_price, refund: existing == null ? null : _refund),
            NotesField(controller: _notes, hint: 'Lot, réaction…'),
            DocumentsField(_documents),
          ],
        ),
      ],
    );
  }
}
