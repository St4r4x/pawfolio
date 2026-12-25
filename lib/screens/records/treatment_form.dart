import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../barcode/barcode_prefill.dart';
import '../../barcode/barcode_scanner_page.dart';
import '../../formatting.dart';
import '../../models/treatment.dart';
import '../../providers/barcode_providers.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/treatments_provider.dart';
import '../../reminders.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/date_field.dart';
import '../../widgets/delete_record_button.dart';
import '../../widgets/documents_field.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/notes_field.dart';
import 'widgets/course_fields.dart';

const treatmentTypeLabels = {
  'dewormer': 'Vermifuge',
  'antiparasitic': 'Antiparasitaire',
  'antibiotic': 'Antibiotique',
  'anti_inflammatory': 'Anti-inflammatoire',
  'supplement': 'Complément',
  'other': 'Autre',
};

class TreatmentForm extends ConsumerStatefulWidget {
  const TreatmentForm({required this.petId, this.existing, this.renews, super.key})
    : assert(existing == null || renews == null);

  final String petId;

  /// The record to change, or null for a new one.
  final Treatment? existing;

  /// The record a new one follows: same treatment, done today, and due again after
  /// the same interval. Saving settles its reminder.
  final Treatment? renews;

  @override
  ConsumerState<TreatmentForm> createState() => _TreatmentFormState();
}

class _TreatmentFormState extends ConsumerState<TreatmentForm> {
  // Chosen here rather than by the database, so that documents can point to a
  // record that isn't saved yet.
  late final _id = widget.existing?.id ?? const Uuid().v4();
  late final _documents = DocumentsDraft(
    petId: widget.petId,
    record: (source: ReminderSource.treatment, id: _id),
  );
  late final _name = TextEditingController(text: (widget.existing ?? widget.renews)?.name);
  late final _amount = TextEditingController(text: (widget.existing ?? widget.renews)?.amount);
  late final _reference = TextEditingController(text: (widget.existing ?? widget.renews)?.reference);
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late String _type = (widget.existing ?? widget.renews)?.type ?? 'dewormer';
  late DateTime _date = widget.existing?.dateGiven ?? DateTime.now();
  late DateTime? _dueDate = widget.existing?.nextDueDate ?? _renewedDueDate();
  late List<TimeOfDay> _times = (widget.existing ?? widget.renews)?.doseTimes ?? const [];
  late DateTime? _lastDay = widget.existing?.lastDay ?? _renewedLastDay();

  bool get _isCourse => _times.isNotEmpty;

  /// Nothing to start over while there is no end to it.
  bool get _isEndless => _isCourse && _lastDay == null;

  DateTime? _renewedDueDate() => switch (widget.renews) {
    Treatment(:final dateGiven, :final nextDueDate?) => renewedDueDate(
      given: dateGiven,
      due: nextDueDate,
      doneOn: _date,
    ),
    _ => null,
  };

  /// As long as the last time.
  DateTime? _renewedLastDay() => switch (widget.renews) {
    Treatment(:final dateGiven, :final lastDay?) => _moved(lastDay, from: dateGiven, to: _date),
    _ => null,
  };

  static DateTime _moved(DateTime date, {required DateTime from, required DateTime to}) =>
      DateTime(date.year, date.month, date.day + daysUntil(to, now: from));

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _reference.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerPage()),
    );
    if (code == null || !mounted) return;
    await applyScannedBarcode(
      code: code,
      nameController: _name,
      referenceController: _reference,
      cache: ref.read(barcodeNameCacheProvider),
      lookupService: ref.read(barcodeLookupServiceProvider),
    );
  }

  Future<void> _save(ProviderContainer container) async {
    final existing = widget.existing;
    final amount = _amount.text.trim();
    final reference = _reference.text.trim();
    final dueDate = _isEndless ? null : _dueDate;
    final treatment = Treatment(
      id: _id,
      petId: widget.petId,
      type: _type,
      name: _name.text.trim(),
      dateGiven: _date,
      nextDueDate: dueDate,
      // Postponed from one due date, not from the next one chosen.
      snoozedUntil: dueDate == existing?.nextDueDate ? existing?.snoozedUntil : null,
      notes: notesOrNull(_notes),
      reference: reference.isEmpty ? null : reference,
      amount: amount.isEmpty ? null : amount,
      doseTimes: _times,
      lastDay: _lastDay,
    );
    // Documents first: if one can't be sent, nothing is saved, and trying again
    // picks up where it stopped.
    await _documents.save(container);
    final repository = container.read(treatmentsRepositoryProvider);
    await switch ((existing, widget.renews)) {
      (null, null) => repository.create(treatment),
      (null, final renews?) => repository.renew(renews.id, treatment),
      _ => repository.update(treatment),
    };
    container.invalidate(treatmentsProvider(widget.petId));
    container.invalidate(upcomingRemindersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AppFormSheet(
      title: existing == null ? 'Nouveau traitement' : 'Modifier le traitement',
      petId: widget.petId,
      validate: () {
        if (_name.text.trim().isEmpty) return 'Indique le nom du traitement.';
        if ({..._times}.length < _times.length) return 'Deux prises sont à la même heure.';
        return null;
      },
      onSave: _save,
      footer: existing == null
          ? null
          : DeleteRecordButton(
              label: 'Supprimer ce traitement',
              deletedMessage: 'Traitement supprimé',
              onDelete: (container) =>
                  container.read(treatmentsRepositoryProvider).delete(existing.id),
              onRestore: (container) =>
                  container.read(treatmentsRepositoryProvider).create(existing),
              refreshes: [treatmentsProvider(widget.petId), upcomingRemindersProvider],
            ),
      fields: [
        LabeledField(
          label: 'Nom du traitement',
          child: TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
          ),
        ),
        LabeledField(
          label: 'Dose (facultatif)',
          child: TextField(
            controller: _amount,
            decoration: const InputDecoration(hintText: '1 comprimé, 2 ml…'),
          ),
        ),
        LabeledField(
          label: 'Référence (facultatif)',
          child: TextField(
            controller: _reference,
            decoration: InputDecoration(
              hintText: 'Code-barres',
              suffixIcon: IconButton(
                icon: const Icon(Icons.qr_code_scanner),
                tooltip: 'Scanner un code-barres',
                onPressed: _scan,
              ),
            ),
          ),
        ),
        LabeledField(
          label: 'Type',
          child: ChoiceChips(
            options: treatmentTypeLabels,
            value: _type,
            onChanged: (type) => setState(() => _type = type),
          ),
        ),
        DateField(
          label: _isCourse ? 'Premier jour' : 'Donné le',
          date: _date,
          onChanged: (date) => setState(() {
            _dueDate = shiftDueDate(_dueDate, from: _date, to: date);
            if (_lastDay case final lastDay?) _lastDay = _moved(lastDay, from: _date, to: date);
            _date = date;
          }),
        ),
        LengthField(
          from: _date,
          several: _isCourse,
          lastDay: _lastDay,
          onChanged: ({required several, lastDay}) => setState(() {
            _lastDay = lastDay;
            if (several != _isCourse) _times = several ? usualDoseTimes[2]! : const [];
          }),
        ),
        if (_isCourse)
          DoseTimesField(
            times: _times,
            announced: _lastDay == null || daysUntil(_lastDay!) >= 0,
            onChanged: (times) => setState(() => _times = times),
          ),
        if (!_isEndless)
          DueDateField(
            startsOver: _isCourse,
            from: _date,
            dueDate: _dueDate,
            onChanged: (date) => setState(() => _dueDate = date),
          ),
        NotesField(controller: _notes, hint: 'Avec le repas, réaction…'),
        DocumentsField(_documents),
      ],
    );
  }
}
