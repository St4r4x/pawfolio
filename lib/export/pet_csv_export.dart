import 'package:csv/csv.dart';

import '../date_only.dart';
import '../formatting.dart';
import 'pet_export_data.dart';

/// One flat table combining every category, since a pet's records don't
/// share a single column shape.
String buildPetExportCsv(PetExportData data) {
  final rows = <List<String>>[
    ['catégorie', 'libellé', 'date', 'rappel', 'notes'],
    for (final v in data.vaccinations) ['Vaccin', ...vaccinationFields(v, vet: data.vetNames[v.vetId])],
    for (final t in data.treatments) ['Traitement', ...treatmentFields(t)],
    for (final w in data.weightEntries) ['Poids', '${w.weightKg} kg', dateOnly(w.recordedAt), '', ''],
    for (final v in data.vetVisits)
      [
        'RDV vétérinaire',
        v.reason,
        dateAndTime(v.visitDate, v.time),
        '',
        [
          ?data.vetNames[v.vetId],
          if (v.price case final price?) paidLabel(price, v.reimbursed),
          ?v.notes,
        ].join(' · '),
      ],
    for (final e in data.journal)
      ['Journal', e.symptom.label, dateAndTime(e.date, e.time), '', e.notes ?? ''],
    for (final h in data.heats)
      [
        'Chaleurs',
        '',
        dateOnly(h.startedOn),
        '',
        [
          if (h.endedOn case final end?) "jusqu'au ${shortDate(end)}",
          ?h.notes,
        ].join(' · '),
      ],
    for (final e in data.expenses)
      [
        'Dépense',
        e.label ?? e.kind.label,
        dateOnly(e.date),
        '',
        [if (e.label != null) e.kind.label, paidLabel(e.price, e.reimbursed)].join(' · '),
      ],
  ];
  return Csv().encode(rows);
}
