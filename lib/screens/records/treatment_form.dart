import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../barcode/barcode_prefill.dart';
import '../../barcode/barcode_scanner_page.dart';
import '../../browser.dart';
import '../../feeding.dart';
import '../../formatting.dart';
import '../../models/pet.dart';
import '../../models/pet_document.dart';
import '../../models/treatment.dart';
import '../../providers/barcode_providers.dart';
import '../../providers/clock_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/treatments_provider.dart';
import '../../providers/weight_entries_provider.dart';
import '../../reminders.dart';
import '../../stock.dart';
import '../../weights.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/date_field.dart';
import '../../widgets/documents_field.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/more_details.dart';
import '../../widgets/notes_field.dart';
import '../../widgets/price_field.dart';
import 'widgets/course_fields.dart';
import 'widgets/stock_field.dart';
import 'record_deletion.dart';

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
    record: (source: DocumentSource.treatment, id: _id),
  );

  /// What the form starts from. Null for a new treatment that follows no other.
  late final _start = switch (widget.renews) {
    final last? => renewedTreatment(last, id: _id, doneOn: DateTime.now()),
    null => widget.existing,
  };
  late final _name = TextEditingController(text: _start?.name);
  late final _amount = TextEditingController(text: _start?.amount);
  late final _reference = TextEditingController(text: _start?.reference);
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late String _type = _start?.type ?? 'dewormer';
  late DateTime _date = _start?.dateGiven ?? DateTime.now();
  late DateTime? _dueDate = _start?.nextDueDate;
  late List<TimeOfDay> _times = _start?.doseTimes ?? const [];
  late DateTime? _lastDay = _start?.lastDay;
  late CourseDays _days = CourseDays.of(_start);

  /// What there was left when this form opened.
  late final _counted = widget.existing?.stock == null ? '' : decimal(widget.existing!.stock!);
  late final _stock = TextEditingController(text: _counted);
  late final _price = PriceField.controllerFor(widget.existing?.price);
  late final _refund = PriceField.controllerFor(widget.existing?.reimbursed);

  /// The other pets it was given to, and what their own record is called: the same each
  /// time saving is tried again.
  final _alsoFor = <String, String>{};

  /// Of the same species only: some of what treats a dog kills a cat. "Autre" can be
  /// anything.
  List<Pet> _similarPets(List<Pet> pets) {
    final species = pets.where((pet) => pet.id == widget.petId).firstOrNull?.species;
    return [
      for (final pet in pets)
        if (pet.id != widget.petId &&
            pet.species == species &&
            species != 'other' &&
            !pet.isInMemory)
          pet,
    ];
  }

  bool get _isCourse => _times.isNotEmpty;

  /// Nothing to start over while there is no end to it.
  bool get _isEndless => _isCourse && _lastDay == null;

  static DateTime _moved(DateTime date, {required DateTime from, required DateTime to}) =>
      DateTime(date.year, date.month, date.day + daysUntil(to, now: from));

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _reference.dispose();
    _notes.dispose();
    _stock.dispose();
    _price.dispose();
    _refund.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerPage()),
    );
    if (code == null || !mounted) return;
    final applied = applyScannedBarcode(
      code: code,
      nameController: _name,
      referenceController: _reference,
      cache: ref.read(barcodeNameCacheProvider),
      lookupService: ref.read(barcodeLookupServiceProvider),
    );
    // Its number is there already: this shows where, even when its name isn't found.
    setState(() {});
    await applied;
  }

  Future<void> _save(ProviderContainer container) async {
    final existing = widget.existing;
    final amount = _amount.text.trim();
    final reference = _reference.text.trim();
    final dueDate = _isEndless ? null : _dueDate;
    final stock = _isCourse ? parseQuantity(_stock.text) : null;
    Treatment treatmentOf(String petId, {required String id}) => Treatment(
      id: id,
      petId: petId,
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
      everyDays: _isCourse ? _days.every : null,
      weekdays: _isCourse ? _days.weekdays : const [],
      // Each pet's own, from the same box: only this one's is counted.
      stock: petId == widget.petId ? stock : null,
      stockPerDose: stockUnitOf(amount).perDose,
      price: petId == widget.petId ? parsePrice(_price.text) : null,
      reimbursed: petId == widget.petId ? PriceField.refundOf(_price, _refund) : null,
    );
    // Documents first: if one can't be sent, nothing is saved, and trying again
    // picks up where it stopped.
    await _documents.save(container);
    final repository = container.read(treatmentsRepositoryProvider);
    // The others first: saving them again changes nothing, if this pet's can't be.
    for (final MapEntry(key: petId, value: id) in _alsoFor.entries) {
      await repository.create(treatmentOf(petId, id: id));
      container.invalidate(treatmentsProvider(petId));
    }
    final treatment = treatmentOf(widget.petId, id: _id);
    await switch ((existing, widget.renews)) {
      (null, null) => repository.create(treatment),
      (null, final renews?) => repository.renew(renews.id, treatment),
      _ => repository.update(treatment, counted: stock != existing?.stock),
    };
    container.invalidate(treatmentsProvider(widget.petId));
    container.invalidate(upcomingRemindersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final similarPets = existing == null
        ? _similarPets(ref.watch(petsProvider).value ?? const [])
        : const <Pet>[];
    return AppFormSheet(
      title: existing == null ? 'Nouveau traitement' : 'Modifier le traitement',
      petId: widget.petId,
      validate: () {
        if (_name.text.trim().isEmpty) return 'Indique le nom du traitement.';
        if ({..._times}.length < _times.length) return 'Deux prises sont à la même heure.';
        if (_isCourse) {
          if (_days.problem(from: _date, until: _lastDay) case final problem?) return problem;
          if (_stock.text.trim().isNotEmpty && parseQuantity(_stock.text) == null) {
            return "Vérifie ce qu'il en reste, par exemple 12.";
          }
        }
        return PriceField.problemWith(_price, refund: _refund);
      },
      onSave: _save,
      deletion: existing == null ? null : recordDeletion(existing),
      fields: [
        LabeledField(
          label: 'Nom du traitement',
          child: TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              // The service that names the product behind a code turns browsers away.
              suffixIcon: ref.watch(browserProvider) != null
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.qr_code_scanner),
                      tooltip: 'Scanner un code-barres',
                      onPressed: _scan,
                    ),
            ),
          ),
        ),
        if (similarPets.isNotEmpty)
          LabeledField(
            label: 'Aussi pour',
            child: Wrap(
              spacing: 8,
              children: [
                for (final Pet(:id, :name) in similarPets)
                  FilterChip(
                    label: Text(name),
                    // The theme only knows about the other kind of chip.
                    labelStyle: _alsoFor.containsKey(id)
                        ? Theme.of(context).chipTheme.secondaryLabelStyle
                        : null,
                    selected: _alsoFor.containsKey(id),
                    onSelected: (selected) => setState(
                      () => selected ? _alsoFor[id] = const Uuid().v4() : _alsoFor.remove(id),
                    ),
                  ),
              ],
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LabeledField(
              label: 'Dose',
              isOptional: true,
              child: TextField(
                controller: _amount,
                decoration: const InputDecoration(hintText: '1 comprimé, 2 ml…'),
              ),
            ),
            _DoseWeights([
              for (final pet in ref.watch(petsProvider).value ?? const <Pet>[])
                if (pet.id == widget.petId || _alsoFor.containsKey(pet.id)) pet,
            ]),
          ],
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
        if (_isCourse) ...[
          DaysField(
            days: _days,
            from: _date,
            until: _lastDay,
            onChanged: (days) => setState(() => _days = days),
          ),
          DoseTimesField(
            times: _times,
            announced: _lastDay == null || daysUntil(_lastDay!) >= 0,
            onChanged: (times) => setState(() => _times = times),
          ),
        ],
        if (!_isEndless)
          DueDateField(
            startsOver: _isCourse,
            from: _date,
            dueDate: _dueDate,
            onChanged: (date) => setState(() => _dueDate = date),
          ),
        MoreDetails(
          summary: [
            if (_isCourse) "ce qu'il en reste",
            'référence',
            'prix',
            'notes',
            'documents',
          ].join(', '),
          // A code just scanned is there, or that of the same treatment last time.
          isOpen: existing != null || _reference.text.isNotEmpty,
          children: [
            if (_isCourse) StockField(controller: _stock, amount: _amount),
            LabeledField(
              label: 'Référence',
              isOptional: true,
              child: TextField(
                controller: _reference,
                decoration: const InputDecoration(hintText: 'Code-barres'),
              ),
            ),
            PriceField(_price, refund: existing == null ? null : _refund),
            NotesField(controller: _notes, hint: 'Avec le repas, réaction…'),
            DocumentsField(_documents),
          ],
        ),
      ],
    );
  }
}

/// What each of these [pets] weighs. Most doses go by it, and a box is for a range of weights:
/// the leaflet says which, not the app.
class _DoseWeights extends ConsumerWidget {
  const _DoseWeights(this.pets);

  final List<Pet> pets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final weights = [
      for (final pet in pets)
        if (ref.watch(weightEntriesProvider(pet.id)).value?.firstOrNull case final last?)
          '${pet.name} : ${WeightUnit.of(pet.species).label(last.weightKg)} le '
              '${shortDate(last.recordedAt)}'
              '${isWeighingOld(last.recordedAt, pet, now: now) ? ', à peser de nouveau' : ''}',
    ];
    return weights.isEmpty
        ? const SizedBox.shrink()
        : NoticeLine(
            '${weights.join('. ')}. La notice donne la dose selon le poids et parfois '
            "l'âge.",
            icon: Icons.monitor_weight_outlined,
          );
  }
}
