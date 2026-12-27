import 'doses.dart';
import 'food_bags.dart';
import 'formatting.dart';
import 'heats.dart';
import 'models/care_routine.dart';
import 'models/expense.dart';
import 'models/heat.dart';
import 'models/journal_entry.dart';
import 'models/pet.dart';
import 'models/treatment.dart';
import 'models/vaccination.dart';
import 'models/vet_visit.dart';
import 'models/weight_entry.dart';
import 'providers/pet_records_provider.dart';
import 'reminders.dart';
import 'spending.dart';
import 'stock.dart';
import 'weights.dart';

/// Something worth knowing about a record, that its own line doesn't say: what the others
/// say about it, most of the time.
typedef Insight = ({String label, String value});

/// How many times something was done, and since when. Nothing the first time.
Iterable<Insight> _times(Iterable<DateTime> dates) sync* {
  if (dates.length < 2) return;
  final first = dates.reduce((a, b) => a.isBefore(b) ? a : b);
  yield (label: 'En tout', value: '${dates.length} fois depuis ${monthLabel(first)}');
}

Iterable<DateTime> _vaccinated(PetRecords records, String name) => [
  for (final it in records.vaccinations)
    if (plainText(it.name) == plainText(name)) it.dateAdministered,
];

Iterable<DateTime> _treated(PetRecords records, String name) => [
  for (final it in records.treatments)
    if (plainText(it.name) == plainText(name)) it.dateGiven,
];

/// The last time [routine] was done, and by whom when [people] says it.
Iterable<Insight> _lastDone(
  CareRoutine routine,
  Map<String, String> people,
  DateTime? now,
) sync* {
  if (routine.doneOn case final day?) {
    yield (
      label: 'La dernière fois',
      value: [
        fromNowLabel(day, now: now),
        if (people[routine.doneBy] case final name?) 'par $name',
      ].join(', '),
    );
  }
}

/// About [record], one of [records]. [vets] has the names of the favorite ones by id,
/// [people] those of the household, and [unit] is what the pet is weighed in.
List<Insight> recordInsights(
  Object record,
  PetRecords records, {
  Map<String, String> vets = const {},
  Map<String, String> people = const {},
  WeightUnit unit = WeightUnit.kilograms,
  DateTime? now,
}) {
  Insight when(DateTime day) => (label: 'Quand', value: fromNowLabel(day, now: now));
  Iterable<Insight> next(DateTime? due, DateTime? snoozed) sync* {
    if (snoozed ?? due case final day?) {
      yield (
        // It may have been done since, or not.
        label: daysUntil(day, now: now) < 0 ? 'Rappel prévu' : 'Prochain rappel',
        value: fromNowLabel(day, now: now),
      );
    }
  }

  return switch (record) {
    final Vaccination it => [
      when(it.dateAdministered),
      ...next(it.nextDueDate, it.snoozedUntil),
      ..._times(_vaccinated(records, it.name)),
      if (it.notes case final notes?) (label: 'Notes', value: notes),
    ],
    final Treatment it => [
      when(it.dateGiven),
      ...next(it.nextDueDate, it.snoozedUntil),
      ..._times(_treated(records, it.name)),
      if (it.reference case final reference?) (label: 'Référence', value: reference),
      if (it.notes case final notes?) (label: 'Notes', value: notes),
    ],
    final VetVisit it => [
      when(it.visitDate),
      if (vets[it.vetId] case final vet?) (label: 'Vétérinaire', value: vet),
      ..._visitBefore(it, records),
      if (it.notes case final notes?) (label: 'Notes', value: notes),
    ],
    final WeightEntry it => [when(it.recordedAt), ..._weightChanges(it, records.weights, unit)],
    final Expense it => [when(it.date), _yearOf(it, records, now)],
    final JournalEntry it => [
      when(it.date),
      ..._times([
        // An observation can be about anything: counting them says nothing.
        if (it.symptom != Symptom.other)
          for (final entry in records.journal)
            if (entry.symptom == it.symptom) entry.date,
      ]),
    ],
    final Heat it => [
      when(it.startedOn),
      if (_before(it, records.heats, (heat) => heat.startedOn) case final last?)
        (
          label: 'Après les précédentes',
          value: gapLabel(daysUntil(it.startedOn, now: last.startedOn)),
        ),
    ],
    final CareRoutine it => [
      (label: 'La prochaine fois', value: shortWeekdayDate(it.nextOn)),
      ..._lastDone(it, people, now),
      if (it.kind.advice case final advice?) (label: 'Bon à savoir', value: advice),
    ],
    _ => const [],
  };
}

/// The one right before [it].
T? _before<T>(T it, List<T> all, DateTime Function(T) dateOf) {
  T? last;
  for (final other in all) {
    if (!dateOf(other).isBefore(dateOf(it))) continue;
    if (last == null || dateOf(other).isAfter(dateOf(last))) last = other;
  }
  return last;
}

Iterable<Insight> _visitBefore(VetVisit visit, PetRecords records) sync* {
  final last = _before(visit, records.vetVisits, (it) => it.visitDate);
  if (last == null) return;
  yield (label: "La fois d'avant", value: '${last.reason}, ${shortDate(last.visitDate)}');
}

Iterable<Insight> _weightChanges(WeightEntry it, List<WeightEntry> all, WeightUnit unit) sync* {
  final last = _before(it, all, (entry) => entry.recordedAt);
  if (last == null) return;
  yield (label: "Depuis la fois d'avant", value: weightChangeLabel(it, last, unit: unit));
  final first = all.reduce((a, b) => a.recordedAt.isBefore(b.recordedAt) ? a : b);
  if (identical(first, last)) return;
  yield (label: 'Depuis la première', value: weightChangeLabel(it, first, unit: unit));
}

/// What was spent on the same thing that year, whichever kind of record says so.
Insight _yearOf(Expense expense, PetRecords records, DateTime? now) => (
  label: '${expense.kind.label} en ${expense.date.year}',
  value: priceLabel(
    totalOf([
      for (final it in spendingOf(records, now: now))
        if (it.kind == expense.kind && it.date.year == expense.date.year) it.price,
    ]),
  ),
);

/// About [item], from the [records] of its pet.
List<Insight> reminderInsights(
  DueItem item,
  PetRecords records, {
  Map<String, String> vets = const {},
  Map<String, String> people = const {},
  WeightUnit unit = WeightUnit.kilograms,
  DateTime? now,
}) {
  final planned = (
    label: 'Prévu',
    value: withTime(shortWeekdayDate(item.dueDate), item.time),
  );
  // What it was due on, when the reminder was postponed.
  Iterable<Insight> firstDue(DateTime? due) sync* {
    if (due != null && daysUntil(due, now: item.dueDate) != 0) {
      yield (label: "D'abord prévu", value: shortWeekdayDate(due));
    }
  }

  Iterable<Insight> lastTime(DateTime day) sync* {
    yield (label: 'La dernière fois', value: fromNowLabel(day, now: now));
  }

  final treatment = records.treatments.where((it) => it.id == item.recordId).firstOrNull;
  return switch (item.source) {
    ReminderSource.vaccination => [
      planned,
      for (final it in records.vaccinations)
        if (it.id == item.recordId) ...[
          ...firstDue(it.nextDueDate),
          ...lastTime(it.dateAdministered),
          if (vets[it.vetId] case final vet?) (label: 'Vétérinaire', value: vet),
          if (it.notes case final notes?) (label: 'Notes', value: notes),
        ],
    ],
    ReminderSource.treatment when treatment != null && item.dose != null => [
      planned,
      (label: 'Rythme', value: treatment.rhythmLabel),
      if (treatment.progressLabel(now: now) case final progress?)
        (label: 'Avancement', value: progress),
      if (treatment.stockLabel case final left?) (label: 'Stock', value: left),
      if (treatment.notes case final notes?) (label: 'Notes', value: notes),
    ],
    ReminderSource.treatment => [
      planned,
      if (treatment != null) ...[
        ...firstDue(treatment.nextDueDate),
        ...lastTime(treatment.dateGiven),
        if (treatment.notes case final notes?) (label: 'Notes', value: notes),
      ],
    ],
    ReminderSource.vetVisit => [
      planned,
      for (final it in records.vetVisits)
        if (it.id == item.recordId) ...[
          if (vets[it.vetId] case final vet?) (label: 'Vétérinaire', value: vet),
          ..._visitBefore(it, records),
        ],
    ],
    ReminderSource.weighing => [
      planned,
      if (records.weights.firstOrNull case final last?)
        (
          label: 'La dernière fois',
          value: '${unit.label(last.weightKg)}, ${fromNowLabel(last.recordedAt, now: now)}',
        ),
    ],
    ReminderSource.stock => [
      if (treatment?.stockLabel case final left?) (label: 'Stock', value: left),
      (label: 'Il en manquera', value: shortWeekdayDate(item.dueDate)),
    ],
    ReminderSource.food => [
      if (item.food case final it?) ...[
        (label: 'Reste', value: 'environ ${foodLabel(it.leftGrams(now: now))}'),
        for (final (:pet, :grams) in it.eaters)
          (label: pet.name, value: '$grams\u00a0g par jour'),
        (label: 'Sac vide', value: 'vers le ${dayMonth(item.dueDate)}'),
      ],
    ],
    ReminderSource.routine => [
      planned,
      if (item.routine case final it?) ...[
        (label: 'Rythme', value: it.rhythm.label),
        ..._lastDone(it, people, now),
        if (it.kind.advice case final advice?) (label: 'Bon à savoir', value: advice),
      ],
    ],
  };
}

/// About [pet] as a whole, from its [records].
List<Insight> petInsights(Pet pet, PetRecords records, {DateTime? now}) {
  String since(String what, DateTime day) => '$what, ${fromNowLabel(day, now: now)}';
  final lastVisit = records.vetVisits.where((visit) => visit.isOver(now: now)).firstOrNull;
  return [
    if (records.reminders.firstOrNull case final next? when !pet.isInMemory)
      // By the phone's clock, as on the reminder's own line: they show together.
      if (daysUntil(next.dueDate) < 0)
        (label: 'En retard', value: '${next.title}, prévu ${fromNowLabel(next.dueDate)}')
      else
        (label: 'Prochain rappel', value: '${next.title}, ${fromNowLabel(next.dueDate)}'),
    if (records.weights.firstOrNull case final last?)
      (
        label: 'Dernière pesée',
        value: since(WeightUnit.of(pet.species).label(last.weightKg), last.recordedAt),
      ),
    if (lastVisit != null)
      (label: 'Dernier rendez-vous', value: since(lastVisit.reason, lastVisit.visitDate)),
  ];
}
