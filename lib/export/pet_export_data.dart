import 'dart:typed_data';

import 'package:flutter/material.dart' show TimeOfDay;

import '../date_only.dart';
import '../doses.dart';
import '../formatting.dart';
import '../models/care_routine.dart';
import '../models/expense.dart';
import '../models/heat.dart';
import '../models/journal_entry.dart';
import '../models/pet.dart';
import '../models/ration.dart';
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
    this.journal = const [],
    this.expenses = const [],
    this.heats = const [],
    this.ration,
    this.routines = const [],
    this.journalPhotos = const {},
    this.vetNames = const {},
    this.photo,
  });

  final Pet pet;
  final List<Vaccination> vaccinations;
  final List<Treatment> treatments;
  final List<WeightEntry> weightEntries;
  final List<VetVisit> vetVisits;
  final List<JournalEntry> journal;
  final List<Expense> expenses;
  final List<Heat> heats;
  final Ration? ration;
  final List<CareRoutine> routines;

  /// What came with the latest entries, by the id of the entry, for the PDF.
  final Map<String, List<JournalPicture>> journalPhotos;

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
      [?vet, if (v.price case final price?) paidLabel(price, v.reimbursed), ?v.notes].join(' · '),
    ];

List<String> treatmentFields(Treatment t) => [
      t.name,
      dateOnly(t.dateGiven),
      t.nextDueDate == null ? '' : dateOnly(t.nextDueDate!),
      [
        ?t.amount,
        if (t.isCourse)
          [
            t.scheduleLabel,
            if (t.lastDay case final lastDay?) "jusqu'au ${shortDate(lastDay)}",
          ].join(', '),
        if (t.price case final price?) paidLabel(price, t.reimbursed),
        ?t.notes,
      ].join(' · '),
    ];

/// "2024-07-01", or "2024-07-01 08:30" when the time is known.
String dateAndTime(DateTime date, TimeOfDay? time) =>
    [dateOnly(date), if (time != null) timeOnly(time)].join(' ');

/// A photo, or what a video looks like.
typedef JournalPicture = ({Uint8List bytes, bool isVideo});
