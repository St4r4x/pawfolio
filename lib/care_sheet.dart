import 'doses.dart';
import 'formatting.dart';
import 'models/care_routine.dart';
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
/// Its time is written out: "Lundi 28 décembre", or "Chaque jour à 8 h et 20 h".
typedef CareTask = ({String label, String when, String? notes});

/// How far to look ahead when nobody said when the stay ends.
const _defaultStay = 30;

/// What is due during the stay, among a pet's own [reminders]. Vaccinations, weighings, what
/// to buy and what can wait for its people are left out: they are not for the person who keeps
/// the pet.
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
    // Every day comes first: there is no missing it. One that skips days may have none
    // during the stay.
    for (final treatment in treatments)
      if (treatment.firstDayFrom(start) case final first? when daysUntil(first, now: last) <= 0)
        (
          label: withAmount(treatment.name, treatment.amount),
          when: [
            treatment.scheduleLabel,
            // Nothing else tells which days, for one out of two.
            if (treatment.everyDays != null)
              'à partir du ${weekdayDate(first)}'
            else if (daysUntil(treatment.dateGiven, now: start) > 0)
              'à partir du ${weekdayDate(treatment.dateGiven)}',
            if (treatment.lastDay case final lastDay? when daysUntil(lastDay, now: last) <= 0)
              "jusqu'au ${weekdayDate(lastDay)} inclus",
          ].join(', '),
          notes: treatment.notes,
        ),
    for (final item in reminders)
      if (item.routine case final routine?)
        if (_cannotWait(routine.rhythm) && daysUntil(item.dueDate, now: last) <= 0)
          (
            label: routine.label,
            when: [
              routine.rhythm.label,
              if (daysUntil(item.dueDate, now: start) > 0)
                'à partir du ${weekdayDate(item.dueDate)}',
            ].join(', '),
            notes: null,
          ),
    for (final item in reminders)
      if (item.source != ReminderSource.vaccination &&
          item.source != ReminderSource.weighing &&
          item.source != ReminderSource.stock &&
          item.source != ReminderSource.routine &&
          item.dose == null &&
          daysUntil(item.dueDate, now: start) >= 0 &&
          daysUntil(item.dueDate, now: last) <= 0)
        (
          label: item.isAppointment ? 'Rendez-vous véto : ${item.label}' : item.title,
          when: capitalized(withTime(weekdayDate(item.dueDate), item.time)),
          notes: notes[item.recordId],
        ),
  ];
}

/// What comes back every other week or more often. A pet's nails are for its own people to cut.
bool _cannotWait(CareRhythm rhythm) => switch (rhythm.unit) {
  CareUnit.day => true,
  CareUnit.week => rhythm.every <= 2,
  CareUnit.month => false,
};

/// "Du 26 décembre 2026 au 2 janvier 2027", or null when no date is known.
String? stayLabel(DateTime? from, DateTime? until) => switch ((from, until)) {
  (null, null) => null,
  (final from?, null) => 'À partir du ${fullDate(from)}',
  (null, final until?) => "Jusqu'au ${fullDate(until)}",
  (final from?, final until?) => 'Du ${fullDate(from)} au ${fullDate(until)}',
};
