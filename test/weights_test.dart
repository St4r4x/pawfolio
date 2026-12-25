import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/weights.dart';

void main() {
  test('weightRangeLabel', () {
    expect(weightRangeLabel((min: 30, max: 33)), '30 à 33 kg');
    expect(weightRangeLabel((min: 4.2, max: 4.5)), '4,2 à 4,5 kg');
    expect(weightRangeLabel((min: 4, max: 4)), '4 kg');
  });

  test('targetStatus says how far off the target a weight is', () {
    const target = (min: 30.0, max: 33.0);
    expect(targetStatus(33.4, target), (urgency: ReminderUrgency.soon, label: '0,4 kg au-dessus'));
    expect(targetStatus(29, target), (urgency: ReminderUrgency.soon, label: '1 kg en dessous'));
    // The limits are part of the target.
    for (final weight in [30.0, 31.5, 33.0]) {
      expect(targetStatus(weight, target).urgency, ReminderUrgency.later);
    }
  });

  test('weightChangeLabel', () {
    WeightEntry entry(double weight, DateTime date) =>
        WeightEntry(id: '', petId: '', weightKg: weight, recordedAt: date);
    final before = entry(32.1, DateTime(2026, 9, 3));
    expect(weightChangeLabel(entry(32.4, DateTime(2026, 12, 2)), before), '+0,3 kg en 3 mois');
    expect(weightChangeLabel(entry(32, DateTime(2026, 9, 4)), before), '−0,1 kg en 1 jour');
    expect(weightChangeLabel(entry(32.1, DateTime(2026, 9, 13)), before), 'Stable en 10 jours');
  });

  test('nextWeighing counts from the last time, but not before the day asked for', () {
    WeighingPlan plan(WeighingRhythm every) => (every: every, from: DateTime(2026, 12, 25));
    DateTime next(WeighingRhythm every, DateTime? last) => nextWeighing(plan(every), last: last);

    expect(next(WeighingRhythm.week, DateTime(2026, 12, 24)), DateTime(2026, 12, 31));
    expect(next(WeighingRhythm.month, DateTime(2026, 12, 31)), DateTime(2027, 1, 31));
    expect(next(WeighingRhythm.quarter, DateTime(2026, 11, 30)), DateTime(2027, 2, 28));
    // Neither a pet weighed long ago nor one that never was is late from the start.
    expect(next(WeighingRhythm.month, DateTime(2025, 1, 3)), DateTime(2026, 12, 25));
    expect(next(WeighingRhythm.month, null), DateTime(2026, 12, 25));
  });

  test('a dog or a cat grows for a year', () {
    final now = DateTime(2026, 12, 24);
    expect(isYoung(DateTime(2025, 12, 25), now: now), isTrue);
    expect(isYoung(DateTime(2025, 12, 24), now: now), isFalse);
    expect(isYoung(null, now: now), isFalse);
  });

  test('aMonthBefore takes the weighing closest to a month', () {
    List<WeightEntry> weighed(List<int> daysAgo) => [
      for (final days in daysAgo)
        WeightEntry(
          id: '$days',
          petId: 'p1',
          weightKg: 10,
          recordedAt: DateTime(2026, 12, 24 - days),
        ),
    ];
    expect(aMonthBefore(weighed([0, 7, 21, 28, 40, 90]))?.id, '28');
    // Counted from the last weighing, not from today.
    expect(aMonthBefore(weighed([10, 38, 60]))?.id, '38');
    expect(aMonthBefore(weighed([0, 7, 90])), isNull);
    expect(aMonthBefore(weighed([0])), isNull);
  });

  test('parseWeight takes a comma or a dot, and refuses anything else', () {
    expect(parseWeight(' 4,5 '), 4.5);
    expect(parseWeight('12.25'), 12.25);
    for (final text in ['', '0', '-3', 'lourd', 'Infinity', 'NaN']) {
      expect(parseWeight(text), isNull, reason: text);
    }
  });
}
