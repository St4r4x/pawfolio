import 'package:flutter/material.dart';

import '../../../formatting.dart';
import '../../../models/pet_document.dart';
import '../../../providers/pet_records_provider.dart';
import '../../../reminders.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/record_tile.dart';
import '../../records/treatment_form.dart';
import '../../records/vaccination_form.dart';
import '../../records/vet_visit_form.dart';
import '../../records/weight_form.dart';

typedef _Entry = ({DateTime date, IconData icon, String title, List<String> details, Widget form});

/// Everything done for a pet so far, most recent first, grouped by year.
/// Tapping a line opens it for editing.
class PetHistory extends StatelessWidget {
  const PetHistory({required this.petId, required this.records, super.key});

  final String petId;
  final PetRecords records;

  String? _documentCount(ReminderSource source, String id) =>
      documentCountLabel(records.documents, (source: source, id: id));

  List<_Entry> _entries() => [
    for (final vaccination in records.vaccinations)
      (
        date: vaccination.dateAdministered,
        icon: Icons.vaccines_outlined,
        title: vaccination.name,
        details: ['Vaccin', ?vaccination.notes, ?_documentCount(ReminderSource.vaccination, vaccination.id)],
        form: VaccinationForm(petId: petId, existing: vaccination),
      ),
    for (final treatment in records.treatments)
      (
        date: treatment.dateGiven,
        icon: Icons.medication_outlined,
        title: treatment.name,
        details: [treatmentTypeLabels[treatment.type] ?? 'Traitement', ?treatment.notes, ?_documentCount(ReminderSource.treatment, treatment.id)],
        form: TreatmentForm(petId: petId, existing: treatment),
      ),
    for (final visit in records.vetVisits)
      (
        date: visit.visitDate,
        icon: Icons.medical_services_outlined,
        title: visit.reason,
        details: ['Rendez-vous', ?visit.notes, ?_documentCount(ReminderSource.vetVisit, visit.id)],
        form: VetVisitForm(petId: petId, existing: visit),
      ),
    for (final weight in records.weights)
      (
        date: weight.recordedAt,
        icon: Icons.monitor_weight_outlined,
        title: weightLabel(weight.weightKg),
        details: ['Poids'],
        form: WeightForm(petId: petId, existing: weight),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byYear = <int, List<_Entry>>{};
    final past = _entries().where((entry) => daysUntil(entry.date) <= 0).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    for (final entry in past) {
      byYear.putIfAbsent(entry.date.year, () => []).add(entry);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text('Historique', style: theme.textTheme.titleLarge)),
        const SizedBox(height: 8),
        if (byYear.isEmpty)
          Text(
            "Rien pour l'instant. Commence par le dernier vaccin ou le poids du jour.",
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
                  icon: entry.icon,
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
