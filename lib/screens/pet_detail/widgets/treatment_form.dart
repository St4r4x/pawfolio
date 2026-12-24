import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../barcode/barcode_prefill.dart';
import '../../../barcode/barcode_scanner_page.dart';
import '../../../models/treatment.dart';
import '../../../providers/barcode_providers.dart';
import '../../../providers/reminders_provider.dart';
import '../../../providers/treatments_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/choice_chips.dart';
import '../../../widgets/date_field.dart';
import '../../../widgets/delete_record_button.dart';
import '../../../widgets/labeled_field.dart';
import '../../../widgets/notes_field.dart';

const treatmentTypeLabels = {
  'dewormer': 'Vermifuge',
  'antiparasitic': 'Antiparasitaire',
  'other': 'Autre',
};

class TreatmentForm extends ConsumerStatefulWidget {
  const TreatmentForm({required this.petId, this.existing, super.key});

  final String petId;
  final Treatment? existing;

  @override
  ConsumerState<TreatmentForm> createState() => _TreatmentFormState();
}

class _TreatmentFormState extends ConsumerState<TreatmentForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _reference = TextEditingController(text: widget.existing?.reference);
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late String _type = widget.existing?.type ?? 'dewormer';
  late DateTime _date = widget.existing?.dateGiven ?? DateTime.now();
  late DateTime? _dueDate = widget.existing?.nextDueDate;

  @override
  void dispose() {
    _name.dispose();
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

  Future<void> _save() async {
    final existing = widget.existing;
    final reference = _reference.text.trim();
    final treatment = Treatment(
      id: existing?.id ?? '',
      petId: widget.petId,
      type: _type,
      name: _name.text.trim(),
      dateGiven: _date,
      nextDueDate: _dueDate,
      notes: notesOrNull(_notes),
      reference: reference.isEmpty ? null : reference,
    );
    final repository = ref.read(treatmentsRepositoryProvider);
    await (existing == null ? repository.create(treatment) : repository.update(treatment));
    ref.invalidate(treatmentsProvider(widget.petId));
    ref.invalidate(upcomingRemindersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AppFormSheet(
      title: existing == null ? 'Nouveau traitement' : 'Modifier le traitement',
      petId: widget.petId,
      validate: () => _name.text.trim().isEmpty ? 'Indique le nom du traitement.' : null,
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
          label: 'Donné le',
          date: _date,
          onChanged: (date) => setState(() {
            _dueDate = shiftDueDate(_dueDate, from: _date, to: date);
            _date = date;
          }),
        ),
        DueDateField(
          from: _date,
          dueDate: _dueDate,
          onChanged: (date) => setState(() => _dueDate = date),
        ),
        NotesField(controller: _notes, hint: 'Dose, réaction…'),
      ],
    );
  }
}
