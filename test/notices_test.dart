import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/notices.dart';

void main() {
  const nine = TimeOfDay(hour: 9, minute: 0);
  final care = NoticeKind.care.usual;
  final appointment = NoticeKind.appointment.usual;

  test('a vaccination or a treatment is announced on the day', () {
    expect(care.on(DateTime(2024, 6, 20)), [DateTime(2024, 6, 20, 9)]);
  });

  test('an appointment is also announced the evening before', () {
    final both = [DateTime(2024, 6, 30, 18), DateTime(2024, 7, 1, 9)];
    for (final time in const [
      null,
      TimeOfDay(hour: 14, minute: 0),
      TimeOfDay(hour: 10, minute: 1),
    ]) {
      expect(appointment.on(DateTime(2024, 7, 1), time: time), both);
    }
  });

  test('nothing is said on the day when it could come after the appointment', () {
    for (final time in const [TimeOfDay(hour: 8, minute: 30), TimeOfDay(hour: 10, minute: 0)]) {
      expect(appointment.on(DateTime(2024, 6, 20), time: time), [DateTime(2024, 6, 19, 18)]);
      // Better the day before, though not asked for, than not at all.
      expect(const NoticeTimes(sameDay: nine).on(DateTime(2024, 6, 20), time: time), [
        DateTime(2024, 6, 19, 18),
      ]);
    }
  });

  test('follow the times chosen, or stay silent', () {
    final date = DateTime(2024, 6, 20);
    const early = TimeOfDay(hour: 8, minute: 0);
    const chosen = NoticeTimes(
      dayBefore: TimeOfDay(hour: 20, minute: 15),
      sameDay: TimeOfDay(hour: 6, minute: 30),
    );
    expect(chosen.on(date, time: early), [
      DateTime(2024, 6, 19, 20, 15),
      DateTime(2024, 6, 20, 6, 30),
    ]);
    expect(const NoticeTimes().on(date, time: early), isEmpty);
  });

  // Only meaningful where clocks change: 31 March 2024 started on winter time.
  test('stay at the same time of day when clocks change', () {
    expect(appointment.on(DateTime(2024, 3, 31)), [
      DateTime(2024, 3, 30, 18),
      DateTime(2024, 3, 31, 9),
    ]);
  });

  test('say in words when they come', () {
    expect(care.label, 'Le jour même vers 9 h');
    expect(appointment.label, 'La veille vers 18 h\nLe jour même vers 9 h');
    expect(const NoticeTimes().label, 'Pas de notification');
  });

  test('the form of an appointment only speaks of those to come', () {
    String? label(int day, {int? hour, required DateTime now}) => appointment.comingLabel(
      DateTime(2024, 6, day),
      time: hour == null ? null : TimeOfDay(hour: hour, minute: 0),
      now: now,
    );
    final noon = DateTime(2024, 6, 15, 12);
    expect(label(17, now: noon), 'Rappel la veille vers 18 h et le jour même vers 9 h');
    expect(label(17, hour: 8, now: noon), 'Rappel la veille vers 18 h');
    expect(label(16, now: DateTime(2024, 6, 15, 20)), 'Rappel le jour même vers 9 h');
    expect(label(15, now: noon), isNull);
    expect(label(1, now: noon), isNull);
  });
}
