import 'dart:typed_data';

import '../date_only.dart';
import '../doses.dart';
import '../formatting.dart';
import '../models/pet.dart';
import '../models/treatment.dart';
import '../models/vaccination.dart';
import '../models/vet_visit.dart';
import '../models/weight_entry.dart';

/// Everything needed to export one pet's health record.
class PetExportData {
  const PetExportData({
    required this.pet,
    required this.vaccinations,
    required this.treatments,
    required this.weightEntries,
    required this.vetVisits,
    this.vetNames = const {},
    this.photo,
  });

  final Pet pet;
  final List<Vaccination> vaccinations;
  final List<Treatment> treatments;
  final List<WeightEntry> weightEntries;
  final List<VetVisit> vetVisits;

  /// The name of each favorite vet, by id.
  final Map<String, String> vetNames;

  /// The pet's own, for the PDF. Null when it has none, or it couldn't be loaded.
  final Uint8List? photo;
}

/// [name, date, nextDue, notes]: vaccinations and treatments look the same in the CSV
/// export.
List<String> vaccinationFields(Vaccination v, {String? vet}) => [
      v.name,
      dateOnly(v.dateAdministered),
      v.nextDueDate == null ? '' : dateOnly(v.nextDueDate!),
      [?vet, ?v.notes].join(' · '),
    ];

List<String> treatmentFields(Treatment t) => [
      t.name,
      dateOnly(t.dateGiven),
      t.nextDueDate == null ? '' : dateOnly(t.nextDueDate!),
      [
        ?t.amount,
        if (t.isCourse)
          [
            t.dailyLabel,
            if (t.lastDay case final lastDay?) "jusqu'au ${shortDate(lastDay)}",
          ].join(', '),
        ?t.notes,
      ].join(' · '),
    ];

/// "2024-07-01", or "2024-07-01 08:30" when the time is known.
String visitDate(VetVisit v) =>
    [dateOnly(v.visitDate), if (v.time case final time?) timeOnly(time)].join(' ');
