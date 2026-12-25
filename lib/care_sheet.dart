import 'package:flutter/material.dart' show TimeOfDay;

import 'formatting.dart';
import 'models/pet.dart';
import 'models/treatment.dart';
import 'reminders.dart';
import 'vets/vet_clinic.dart';

/// Everything someone needs to look after a pet while its people are away.
class CareSheet {
  const CareSheet({
    required this.pet,
    this.from,
    this.until,
    this.tasks = const [],
    this.vet,
  });

  final Pet pet;

  /// The stay, whose ends can each be left open.
  final DateTime? from;
  final DateTime? until;
  final List<CareTask> tasks;
  final VetClinic? vet;
}

/// Something planned during the stay: a treatment to give, or a visit to the vet.
typedef CareTask = ({String label, DateTime date, TimeOfDay? time, String? notes});

/// How far to look ahead when nobody said when the stay ends.
const _defaultStay = 30;

/// What is due during the stay, among a pet's own [reminders]. Vaccinations are
/// left out: they are not for the person who keeps the pet.
List<CareTask> careTasks({
  required Iterable<DueItem> reminders,
  required Iterable<Treatment> treatments,
  required DateTime now,
  DateTime? from,
  DateTime? until,
}) {
  final start = from ?? now;
  final last = until ?? DateTime(start.year, start.month, start.day + _defaultStay);
  final notes = {for (final treatment in treatments) treatment.id: treatment.notes};
  return [
    for (final item in reminders)
      if (item.source != ReminderSource.vaccination &&
          daysUntil(item.dueDate, now: start) >= 0 &&
          daysUntil(item.dueDate, now: last) <= 0)
        (
          label: item.isAppointment ? 'Rendez-vous véto : ${item.label}' : item.label,
          date: item.dueDate,
          time: item.time,
          notes: notes[item.recordId],
        ),
  ];
}

/// "Du 26 décembre 2026 au 2 janvier 2027", or null when no date is known.
String? stayLabel(DateTime? from, DateTime? until) => switch ((from, until)) {
  (null, null) => null,
  (final from?, null) => 'À partir du ${fullDate(from)}',
  (null, final until?) => "Jusqu'au ${fullDate(until)}",
  (final from?, final until?) => 'Du ${fullDate(from)} au ${fullDate(until)}',
};
