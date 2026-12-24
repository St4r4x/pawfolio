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

  test('parseWeight takes a comma or a dot, and refuses anything else', () {
    expect(parseWeight(' 4,5 '), 4.5);
    expect(parseWeight('12.25'), 12.25);
    for (final text in ['', '0', '-3', 'lourd', 'Infinity', 'NaN']) {
      expect(parseWeight(text), isNull, reason: text);
    }
  });
}
