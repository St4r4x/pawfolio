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
  });

  final Pet pet;
  final List<Vaccination> vaccinations;
  final List<Treatment> treatments;
  final List<WeightEntry> weightEntries;
  final List<VetVisit> vetVisits;
}

/// Who the pet is, one line per thing known about it.
List<String> identityLines(Pet pet) => [
      speciesLabel(pet.species),
      ?pet.breed,
      if (pet.birthDate case final birthDate?) 'Né(e) le ${dateOnly(birthDate)}',
      ?sexLabel(pet),
      if (pet.microchip case final microchip?) 'Puce : ${microchipLabel(microchip)}',
      if (pet.allergies case final allergies?) 'Allergies : $allergies',
    ];

/// Shared row shape ([name, date, nextDue, notes]) — vaccinations and
/// treatments look the same in both the CSV and PDF export.
List<String> vaccinationFields(Vaccination v) => [
      v.name,
      dateOnly(v.dateAdministered),
      v.nextDueDate == null ? '' : dateOnly(v.nextDueDate!),
      v.notes ?? '',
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
