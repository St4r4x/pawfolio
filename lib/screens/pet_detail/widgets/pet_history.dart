import 'package:flutter/material.dart';

import '../../../doses.dart';
import '../../../formatting.dart';
import '../../../models/pet.dart';
import '../../../models/pet_document.dart';
import '../../../models/treatment.dart';
import '../../../providers/pet_records_provider.dart';
import '../../../weights.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/choice_chips.dart';
import '../../../widgets/record_tile.dart';
import '../../records/journal_form.dart';
import '../../records/treatment_form.dart';
import '../../records/vaccination_form.dart';
import '../../records/vet_visit_form.dart';
import '../../records/weight_form.dart';

enum _Kind {
  vaccination('Vaccins', Icons.vaccines_outlined),
  treatment('Traitements', Icons.medication_outlined),
  visit('Rendez-vous', Icons.medical_services_outlined),
  weight('Poids', Icons.monitor_weight_outlined),
  journal('Journal', Icons.edit_note);

  const _Kind(this.label, this.icon);

  final String label;
  final IconData icon;
}

typedef _Entry = ({_Kind kind, DateTime date, String title, List<String> details, Widget form});

/// Everything done for a pet so far, most recent first, grouped by year.
/// Tapping a line opens it for editing.
class PetHistory extends StatefulWidget {
  const PetHistory({required this.pet, required this.records, super.key});

  final Pet pet;
  final PetRecords records;

  @override
  State<PetHistory> createState() => _PetHistoryState();
}

class _PetHistoryState extends State<PetHistory> {
  /// The only kind of record shown, or null for all of them.
  _Kind? _kind;

  String get petId => widget.pet.id;
  PetRecords get records => widget.records;

  String? _documentCount(DocumentSource source, String id) =>
      documentCountLabel(records.documents, (source: source, id: id));

  List<_Entry> _entries() => [
    for (final vaccination in records.vaccinations)
      (
        kind: _Kind.vaccination,
        date: vaccination.dateAdministered,
        title: vaccination.name,
        details: ['Vaccin', ?vaccination.notes, ?_documentCount(DocumentSource.vaccination, vaccination.id)],
        form: VaccinationForm(petId: petId, existing: vaccination),
      ),
    for (final treatment in records.treatments)
      (
        kind: _Kind.treatment,
        date: treatment.dateGiven,
        title: treatment.name,
        details: [
          treatmentTypeLabels[treatment.type] ?? 'Traitement',
          ?treatment.amount,
          if (treatment.isCourse) treatment.periodLabel,
          ?treatment.notes,
          ?_documentCount(DocumentSource.treatment, treatment.id),
        ],
        form: TreatmentForm(petId: petId, existing: treatment),
      ),
    for (final visit in records.vetVisits)
      (
        kind: _Kind.visit,
        date: visit.visitDate,
        title: visit.reason,
        details: [
          'Rendez-vous',
          if (visit.price case final price?) priceLabel(price),
          ?visit.notes,
          ?_documentCount(DocumentSource.vetVisit, visit.id),
        ],
        form: VetVisitForm(petId: petId, existing: visit),
      ),
    for (final weight in records.weights)
      (
        kind: _Kind.weight,
        date: weight.recordedAt,
        title: WeightUnit.of(widget.pet.species).label(weight.weightKg),
        details: ['Poids'],
        form: WeightForm(petId: petId, existing: weight),
      ),
    for (final entry in records.journal)
      (
        kind: _Kind.journal,
        date: entry.date,
        title: entry.symptom.label,
        details: ['Journal', ?entry.notes, ?_documentCount(DocumentSource.journal, entry.id)],
        form: JournalForm(petId: petId, existing: entry),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byYear = <int, List<_Entry>>{};
    final past = _entries().where((entry) => daysUntil(entry.date) <= 0).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final kinds = {for (final entry in past) entry.kind};
    // Its last record may have been deleted since it was chosen.
    final kind = kinds.contains(_kind) ? _kind : null;
    for (final entry in past.where((entry) => kind == null || entry.kind == kind)) {
      byYear.putIfAbsent(entry.date.year, () => []).add(entry);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text('Historique', style: theme.textTheme.titleLarge)),
        const SizedBox(height: 8),
        if (kinds.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ChoiceChips<_Kind?>(
              options: {
                null: 'Tout',
                for (final kind in _Kind.values)
                  if (kinds.contains(kind)) kind: kind.label,
              },
              value: kind,
              onChanged: (kind) => setState(() => _kind = kind),
            ),
          ),
        if (byYear.isEmpty)
          Text(
            widget.pet.isInMemory
                ? 'Rien de noté.'
                : "Rien pour l'instant. Commence par le dernier vaccin ou le poids du jour.",
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
        for (final MapEntry(key: year, value: entries) in byYear.entries) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '$year',
              style: theme.textTheme.labelMedium!.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          TileCard(
            tiles: [
              for (final entry in entries)
                RecordTile(
                  icon: entry.kind.icon,
                  title: entry.title,
                  details: entry.details,
                  date: dayMonth(entry.date),
                  onEdit: () => showFormSheet(context, entry.form),
                ),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ],
    );
  }
}
