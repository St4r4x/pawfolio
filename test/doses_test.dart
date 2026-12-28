import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/doses.dart';
import 'package:pawfolio/models/treatment.dart';

const _morning = TimeOfDay(hour: 8, minute: 0);
const _evening = TimeOfDay(hour: 20, minute: 0);

/// A week from 24 December, morning and evening, unless told otherwise.
Treatment _course({
  DateTime? from,
  DateTime? lastDay,
  bool endless = false,
  List<TimeOfDay> times = const [_morning, _evening],
  Iterable<GivenDose> given = const {},
  int? everyDays,
  List<int> weekdays = const [],
}) => Treatment(
  id: 't1',
  petId: 'p1',
  type: 'other',
  name: 'Amoxicilline',
  dateGiven: from ?? DateTime(2026, 12, 24),
  doseTimes: times,
  lastDay: endless ? null : lastDay ?? DateTime(2026, 12, 30),
  everyDays: everyDays,
  weekdays: weekdays,
  given: {for (final dose in given) dose: (by: null, at: null, sitter: null)},
);

void main() {
  DateTime? next(Treatment course, DateTime now) => course.dosesToCome(now: now).firstOrNull?.at;

  test('a dose can be given until the next one is due, then it is over', () {
    final course = _course();
    expect(next(course, DateTime(2026, 12, 23, 12)), DateTime(2026, 12, 24, 8));
    expect(next(course, DateTime(2026, 12, 24, 8, 30)), DateTime(2026, 12, 24, 8));
    expect(next(course, DateTime(2026, 12, 24, 19, 59)), DateTime(2026, 12, 24, 8));
    expect(next(course, DateTime(2026, 12, 24, 20)), DateTime(2026, 12, 24, 20));
    // Past midnight, the evening dose is late rather than lost.
    expect(next(course, DateTime(2026, 12, 25, 0, 30)), DateTime(2026, 12, 24, 20));
    expect(next(course, DateTime(2026, 12, 25, 8)), DateTime(2026, 12, 25, 8));
  });

  test('once ticked, a dose makes way for the next one', () {
    final course = _course(
      given: {(day: DateTime(2026, 12, 24), number: 0), (day: DateTime(2026, 12, 24), number: 1)},
    );
    expect(next(course, DateTime(2026, 12, 24, 20, 5)), DateTime(2026, 12, 25, 8));
  });

  test('stops after the last dose of the last day', () {
    final course = _course();
    expect(course.dosesToCome(now: DateTime(2026, 12, 24)), hasLength(14));
    expect(next(course, DateTime(2026, 12, 31, 7)), DateTime(2026, 12, 30, 20));
    expect(next(course, DateTime(2026, 12, 31, 8)), isNull);
    expect(
      next(
        _course(given: {(day: DateTime(2026, 12, 30), number: 1)}),
        DateTime(2026, 12, 30, 21),
      ),
      isNull,
    );
  });

  test('without a last day, goes on for as long as needed', () {
    final course = _course(endless: true, times: const [_morning]);
    final doses = course.dosesToCome(now: DateTime(2028, 2, 28, 9)).take(3);
    expect(doses.map((dose) => dose.at), [
      DateTime(2028, 2, 28, 8),
      DateTime(2028, 2, 29, 8),
      DateTime(2028, 3, 1, 8),
    ]);
  });

  test('keeps its hours when the clocks change', () {
    // 28 March 2027 has 23 hours in Paris, 31 October has 25.
    for (final day in [DateTime(2027, 3, 27), DateTime(2027, 10, 30)]) {
      final course = _course(from: day, endless: true);
      expect(course.dosesToCome(now: day).take(6).map((dose) => (dose.day.day, dose.time.hour)), [
        for (var i = 0; i < 3; i++) ...[
          (DateTime(day.year, day.month, day.day + i).day, 8),
          (DateTime(day.year, day.month, day.day + i).day, 20),
        ],
      ]);
    }
  });

  test('says who ticked a dose, and when, as far as it is known', () {
    const names = {'u1': 'toi', 'u2': 'Alix'};
    final now = DateTime(2026, 12, 25, 9);
    String? label(String? by, DateTime? at) => tickLabel((by: by, at: at, sitter: null), names, now: now);

    expect(label('u2', DateTime(2026, 12, 25, 8, 12)), 'noté par Alix à 8 h 12');
    expect(label('u1', DateTime(2026, 12, 24, 20)), 'noté par toi hier à 20 h');
    expect(label('u2', DateTime(2026, 12, 23, 20)), 'noté par Alix le 23 déc. à 20 h');
    // Someone who left the household.
    expect(label('u3', DateTime(2026, 12, 25, 8, 12)), 'noté à 8 h 12');
    expect(label('u2', null), 'noté par Alix');
    expect(label(null, null), isNull);
    // Whoever looks after it for a while has no account.
    expect(
      tickLabel((by: null, at: DateTime(2026, 12, 25, 8), sitter: 'Léa'), const {}, now: now),
      'noté par Léa à 8 h',
    );
  });

  test('something given once has no doses', () {
    final once = _course(times: const [], endless: true);
    expect(once.isCourse, isFalse);
    expect(once.isUnderWay(now: DateTime(2026, 12, 24)), isFalse);
    expect(once.dosesToCome(now: DateTime(2026, 12, 24)), isEmpty);
    expect(once.dosesOn(DateTime(2026, 12, 24)), isEmpty);
  });

  test('is under way until the end of its last day', () {
    expect(_course().isUnderWay(now: DateTime(2026, 12, 20)), isTrue);
    expect(_course().isUnderWay(now: DateTime(2026, 12, 30, 23)), isTrue);
    expect(_course().isUnderWay(now: DateTime(2026, 12, 31)), isFalse);
    expect(_course(endless: true).isUnderWay(now: DateTime(2036)), isTrue);
  });

  test('has doses only on its days', () {
    expect(_course().dosesOn(DateTime(2026, 12, 23)), isEmpty);
    expect(_course().dosesOn(DateTime(2026, 12, 24, 15)), hasLength(2));
    expect(_course().dosesOn(DateTime(2026, 12, 30)), hasLength(2));
    expect(_course().dosesOn(DateTime(2026, 12, 31)), isEmpty);
  });

  test('can be ticked from three hours before', () {
    final evening = _course().dosesOn(DateTime(2026, 12, 24)).last;
    expect(evening.isReady(now: DateTime(2026, 12, 24, 16, 59)), isFalse);
    expect(evening.isReady(now: DateTime(2026, 12, 24, 17)), isTrue);
    expect(evening.isReady(now: DateTime(2026, 12, 25, 1)), isTrue);
  });

  test('says how it goes', () {
    final course = _course(lastDay: DateTime(2027, 1, 2));
    expect(course.rhythmLabel, '2 fois par jour');
    expect(course.scheduleLabel, 'Chaque jour à 8 h et 20 h');
    expect(course.periodLabel, 'du 24 déc. au 2 janv. 2027');
    expect(course.progressLabel(now: DateTime(2026, 12, 22)), 'commence le 24 déc.');
    expect(course.progressLabel(now: DateTime(2026, 12, 23)), 'commence demain');
    expect(course.progressLabel(now: DateTime(2026, 12, 24)), 'jour 1 sur 10');
    expect(course.progressLabel(now: DateTime(2027, 1, 2)), 'jour 10 sur 10');
    expect(_course(lastDay: DateTime(2026, 12, 24)).periodLabel, 'le 24 déc. 2026');

    final endless = _course(endless: true);
    expect(endless.periodLabel, 'depuis le 24 déc. 2026');
    expect(endless.progressLabel(now: DateTime(2026, 12, 25)), isNull);

    expect(
      timesLabel(const [_morning, TimeOfDay(hour: 14, minute: 30), _evening]),
      '8 h, 14 h 30 et 20 h',
    );
    expect(timesLabel(const [_morning]), '8 h');
  });

  group('a treatment that skips days', () {
    // 24 December 2026 is a Thursday.
    List<String> days(Treatment course, {DateTime? now}) => [
      for (final dose in course.dosesToCome(now: now ?? DateTime(2026, 12, 24)).take(5))
        '${dose.day.day}/${dose.day.month} ${dose.time.hour} h',
    ];

    test('one day out of two counts from the first', () {
      final course = _course(times: const [_morning], everyDays: 2, endless: true);
      expect(days(course), ['24/12 8 h', '26/12 8 h', '28/12 8 h', '30/12 8 h', '1/1 8 h']);
      expect(course.dosesOn(DateTime(2026, 12, 25)), isEmpty);
      expect(course.dosesOn(DateTime(2026, 12, 26)), hasLength(1));
      // Nor before it starts.
      expect(course.dosesOn(DateTime(2026, 12, 22)), isEmpty);
    });

    test('keeps to its days when the clocks change', () {
      final course = _course(
        from: DateTime(2027, 3, 26),
        times: const [_morning],
        everyDays: 2,
        endless: true,
      );
      expect(days(course, now: DateTime(2027, 3, 26)).take(3), [
        '26/3 8 h',
        '28/3 8 h',
        '30/3 8 h',
      ]);
    });

    test('some days of the week, until the last day', () {
      final course = _course(weekdays: const [1, 5], lastDay: DateTime(2026, 12, 29));
      expect(days(course), ['25/12 8 h', '25/12 20 h', '28/12 8 h', '28/12 20 h']);
      expect(course.firstDayFrom(DateTime(2026, 12, 20)), DateTime(2026, 12, 25));
      expect(course.firstDayFrom(DateTime(2026, 12, 26)), DateTime(2026, 12, 28));
      expect(course.firstDayFrom(DateTime(2026, 12, 29)), isNull);
    });

    test('a dose can be given a day late, not two', () {
      final course = _course(times: const [_morning], everyDays: 2);
      expect(next(course, DateTime(2026, 12, 25, 7, 59)), DateTime(2026, 12, 24, 8));
      expect(next(course, DateTime(2026, 12, 25, 8)), DateTime(2026, 12, 26, 8));
    });

    test('is over after its last dose, whatever is left of the days', () {
      final course = _course(weekdays: const [1], lastDay: DateTime(2027, 1, 2));
      expect(next(course, DateTime(2026, 12, 29, 12)), isNull);
    });

    test('says which days', () {
      expect(_course(everyDays: 2, times: const [_morning]).rhythmLabel, 'un jour sur deux');
      expect(_course(everyDays: 2).rhythmLabel, '2 fois, un jour sur deux');
      expect(_course(everyDays: 3).daysLabel, 'tous les 3 jours');
      expect(_course(weekdays: const [1, 3, 5]).rhythmLabel, '2 fois, lundi, mercredi et vendredi');
      expect(_course(everyDays: 2).scheduleLabel, 'Un jour sur deux à 8 h et 20 h');
      expect(
        _course(weekdays: const [1, 4], times: const [_morning]).scheduleLabel,
        'Lundi et jeudi à 8 h',
      );
      expect(_course(weekdays: const [7]).scheduleLabel, 'Chaque dimanche à 8 h et 20 h');
    });
  });
}
