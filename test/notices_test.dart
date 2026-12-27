import 'due_item.dart';
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/models/treatment.dart';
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

  test('are checked a little before, once a day at least', () {
    final now = DateTime(2024, 6, 20, 8);
    DateTime next(List<DateTime> due, DateTime now) => nextCheck(
      noticesOf([for (final date in due) dueItem('Rage', date)], const NoticeChoices(), now: now),
      now: now,
    );

    final today = DateTime(2024, 6, 20, 8, 50);
    expect(next([DateTime(2024, 6, 21), DateTime(2024, 6, 20)], now), today);
    // That one is under way: the next one.
    expect(next([DateTime(2024, 6, 20), DateTime(2024, 6, 21)], today), DateTime(2024, 6, 21, 8, 50));
    expect(next([DateTime(2024, 7, 20)], now), DateTime(2024, 6, 21, 8));
    expect(next([], now), DateTime(2024, 6, 21, 8));
  });

  test('ask once more a few days after, unless they stay silent', () {
    final date = DateTime(2024, 6, 29);
    expect(care.againAfter(date), DateTime(2024, 7, 2, 9));
    expect(
      const NoticeTimes(dayBefore: TimeOfDay(hour: 20, minute: 15)).againAfter(date),
      DateTime(2024, 7, 2, 20, 15),
    );
    expect(const NoticeTimes().againAfter(date), isNull);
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

  group('doses to announce', () {
    DueItem course({int perDay = 2, DateTime? lastDay, String name = 'Amoxicilline'}) =>
        DueItem.nextDose(
          Treatment(
            id: name,
            petId: 'p1',
            type: 'other',
            name: name,
            dateGiven: DateTime(2026, 12, 24),
            doseTimes: [for (var i = 0; i < perDay; i++) TimeOfDay(hour: 8 + 3 * i, minute: 0)],
            lastDay: lastDay,
          ),
          petName: 'Rex',
          now: DateTime(2026, 12, 24, 9),
        )!;
    final now = DateTime(2026, 12, 24, 9);

    test('are all those left, the earliest first', () {
      final (:announced, :next) = dosesToAnnounce([
        course(lastDay: DateTime(2026, 12, 25)),
        course(name: 'Collyre', perDay: 1, lastDay: DateTime(2026, 12, 25)),
        dueItem('Rage', DateTime(2026, 12, 25)),
      ], now: now);
      expect([for (final (item, dose) in announced) (item.label, dose.at)], [
        ('Amoxicilline', DateTime(2026, 12, 24, 11)),
        ('Amoxicilline', DateTime(2026, 12, 25, 8)),
        ('Collyre', DateTime(2026, 12, 25, 8)),
        ('Amoxicilline', DateTime(2026, 12, 25, 11)),
      ]);
      expect(next, isNull);
    });

    group('come once more', () {
      /// When each notification of [items] comes, what it says and until when.
      List<(DateTime, String, DateTime?)> notices(
        List<DueItem> items, {
        DateTime? at,
        NoticeChoices choices = const NoticeChoices(),
      }) => [
        for (final notice in noticesOf(items, choices, now: at ?? now))
          (notice.at, notice.lines.single, notice.until),
      ];
      final today = DateTime(2026, 12, 24);
      final until = DateTime(2026, 12, 25, 8);
      const asked = 'À donner à 11 h : Amoxicilline';

      test('half an hour later, in place of the first time', () {
        expect(notices([course(lastDay: today)]), [
          (DateTime(2026, 12, 24, 11), asked, DateTime(2026, 12, 24, 11, 30)),
          (DateTime(2026, 12, 24, 11, 30), 'Oublié ? $asked', until),
        ]);
      });

      test('even when the app was opened in between, and nothing ticked', () {
        expect(notices([course(lastDay: today)], at: DateTime(2026, 12, 24, 11, 10)), [
          (DateTime(2026, 12, 24, 11, 30), 'Oublié ? $asked', until),
        ]);
      });

      test('unless the user would rather not', () {
        expect(
          notices([course(lastDay: today)], choices: const NoticeChoices(repeatsDoses: false)),
          [(DateTime(2026, 12, 24, 11), asked, until)],
        );
      });

      test('but not once the next one is due', () {
        final often = DueItem.nextDose(
          Treatment(
            id: 'Collyre',
            petId: 'p1',
            type: 'other',
            name: 'Collyre',
            dateGiven: today,
            doseTimes: const [
              TimeOfDay(hour: 10, minute: 0),
              TimeOfDay(hour: 10, minute: 30),
            ],
            lastDay: today,
          ),
          petName: 'Rex',
          now: now,
        )!;
        expect(
          [for (final (at, line, _) in notices([often])) (at.hour, at.minute, line)],
          [
            (10, 0, 'À donner à 10 h : Collyre'),
            (10, 30, 'À donner à 10 h 30 : Collyre'),
            (11, 0, 'Oublié ? À donner à 10 h 30 : Collyre'),
          ],
        );
      });

      test('apart from what is due by then', () {
        final eleven = DueItem.nextDose(
          Treatment(
            id: 'Collyre',
            petId: 'p1',
            type: 'other',
            name: 'Collyre',
            dateGiven: today,
            doseTimes: const [TimeOfDay(hour: 11, minute: 30)],
            lastDay: today,
          ),
          petName: 'Rex',
          now: now,
        )!;
        expect(
          [
            for (final (at, line, _) in notices([course(lastDay: today), eleven]))
              if (at.minute == 30 && at.hour == 11) line,
          ],
          unorderedEquals(['Oublié ? $asked', 'À donner à 11 h 30 : Collyre']),
        );
      });
    });

    test('stop after a month, and tell which one comes next', () {
      final (:announced, :next) = dosesToAnnounce([course(perDay: 1)], now: now);
      expect(announced.first.$2.at, DateTime(2026, 12, 25, 8));
      expect(announced.last.$2.at, DateTime(2027, 1, 22, 8));
      expect(next?.at, DateTime(2027, 1, 23, 8));
    });

    test('leave room for the alarms of everything else', () {
      final (:announced, :next) = dosesToAnnounce([
        for (final name in ['A', 'B']) course(name: name, perDay: 3),
      ], now: now);
      expect(announced, hasLength(100));
      expect(next?.at.isBefore(announced.last.$2.at), isFalse);
    });
  });
}
