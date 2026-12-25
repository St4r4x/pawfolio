import 'formatting.dart';
import 'models/weight_entry.dart';
import 'reminders.dart';

/// The weights, in kilograms, between which a pet is in good shape. Chosen by
/// its owner or their vet: the app never suggests one.
typedef WeightRange = ({double min, double max});

/// "30 à 33 kg"
String weightRangeLabel(WeightRange range) => range.min == range.max
    ? weightLabel(range.min)
    : '${decimal(range.min)} à ${weightLabel(range.max)}';

/// How often to weigh a pet, by its name in the database.
enum WeighingRhythm {
  week('Chaque semaine'),
  month('Chaque mois'),
  quarter('Tous les 3 mois');

  const WeighingRhythm(this.label);

  final String label;

  static WeighingRhythm? fromJson(Object? json) =>
      values.where((rhythm) => rhythm.name == json).firstOrNull;

  DateTime after(DateTime date) => switch (this) {
    week => DateTime(date.year, date.month, date.day + 7),
    month => addMonths(date, 1),
    quarter => addMonths(date, 3),
  };
}

/// When to be reminded to weigh a pet: so long after the last time, but never before
/// [from], the day the reminder was asked for or postponed to.
typedef WeighingPlan = ({WeighingRhythm every, DateTime from});

/// When to weigh a pet again. [last] is null when it never was.
DateTime nextWeighing(WeighingPlan plan, {DateTime? last}) {
  final due = last == null ? plan.from : plan.every.after(last);
  return due.isBefore(plan.from) ? plan.from : due;
}

/// Where a weight stands against the target: "Dans la cible", or how far off.
({ReminderUrgency urgency, String label}) targetStatus(double weightKg, WeightRange target) {
  String gap(double kilograms) => weightLabel((kilograms * 1000).round() / 1000);
  if (weightKg > target.max) {
    return (urgency: ReminderUrgency.soon, label: '${gap(weightKg - target.max)} au-dessus');
  }
  if (weightKg < target.min) {
    return (urgency: ReminderUrgency.soon, label: '${gap(target.min - weightKg)} en dessous');
  }
  return (urgency: ReminderUrgency.later, label: 'Dans la cible');
}

/// "+0,3 kg en 3 mois", from one weighing to the next.
String weightChangeLabel(WeightEntry last, WeightEntry previous) {
  final grams = ((last.weightKg - previous.weightKg) * 1000).round();
  final change = grams == 0
      ? 'Stable'
      : '${grams > 0 ? '+' : '−'}${weightLabel(grams.abs() / 1000)}';
  final days = daysUntil(last.recordedAt, now: previous.recordedAt);
  final months = (days / 30.4).round();
  return '$change en ${days < 45 ? '$days jour${days > 1 ? 's' : ''}' : '$months mois'}';
}

/// Whether a pet born on [birthDate] may still be growing, as most dogs and cats do for
/// a year.
bool isYoung(DateTime? birthDate, {DateTime? now}) =>
    birthDate != null && daysUntil(addMonths(birthDate, 12), now: now) > 0;

/// The weighing closest to a month before the last one, or null. [entries] has the most
/// recent first.
WeightEntry? aMonthBefore(List<WeightEntry> entries) {
  WeightEntry? closest;
  int gap(WeightEntry entry) => daysUntil(entries.first.recordedAt, now: entry.recordedAt);
  for (final entry in entries.where((entry) => gap(entry) >= 20 && gap(entry) <= 45)) {
    if (closest == null || (gap(entry) - 30).abs() < (gap(closest) - 30).abs()) closest = entry;
  }
  return closest;
}

/// The weight typed in a field, with a comma or a dot. Null when it isn't one.
double? parseWeight(String text) {
  final weight = double.tryParse(text.trim().replaceAll(',', '.'));
  return weight != null && weight > 0 && weight.isFinite ? weight : null;
}
