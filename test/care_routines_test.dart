import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/care_sheet.dart';
import 'package:pawfolio/models/care_routine.dart';
import 'package:pawfolio/notices.dart';
import 'package:pawfolio/notifications/notice_tap.dart';
import 'package:pawfolio/reminders.dart';

import 'due_item.dart';

CareRoutine _routine({
  CareKind kind = CareKind.nails,
  String? name,
  CareRhythm rhythm = (every: 1, unit: CareUnit.month),
  required DateTime dueFrom,
  DateTime? doneOn,
  String? doneBy,
}) => CareRoutine(
  id: 'c1',
  petId: 'p1',
  kind: kind,
  name: name,
  rhythm: rhythm,
  dueFrom: dueFrom,
  doneOn: doneOn,
  doneBy: doneBy,
);

void main() {
  final now = DateTime(2026, 12, 24, 15);
  final today = DateTime(2026, 12, 24);

  group('the next time', () {
    test('is the first day without a last time', () {
      expect(_routine(dueFrom: today).nextOn, today);
    });

    test('is that long after the last one', () {
      DateTime next(CareRhythm rhythm) =>
          _routine(rhythm: rhythm, dueFrom: DateTime(2026), doneOn: today).nextOn;
      expect(next((every: 1, unit: CareUnit.day)), DateTime(2026, 12, 25));
      expect(next((every: 2, unit: CareUnit.week)), DateTime(2027, 1, 7));
      expect(next((every: 3, unit: CareUnit.month)), DateTime(2027, 3, 24));
      // There is no 31 February.
      expect(
        _routine(dueFrom: DateTime(2026), doneOn: DateTime(2027, 1, 31)).nextOn,
        DateTime(2027, 2, 28),
      );
    });

    test('is never before the day it was postponed to', () {
      final postponed = _routine(dueFrom: DateTime(2026, 12, 31), doneOn: DateTime(2026, 11, 20));
      expect(postponed.nextOn, DateTime(2026, 12, 31));
    });
  });

  test('every rhythm has a name', () {
    expect([for (final rhythm in careRhythms) rhythm.label], [
      'Chaque jour',
      'Un jour sur deux',
      'Chaque semaine',
      'Toutes les 2 semaines',
      'Chaque mois',
      'Tous les 2 mois',
      'Tous les 3 mois',
    ]);
    expect((every: 10, unit: CareUnit.day).label, 'Tous les 10 jours');
    // Those to start from can be chosen.
    expect(careRhythms, containsAll({for (final kind in CareKind.values) kind.usual}));
  });

  test('only what makes sense for the pet is offered', () {
    expect(CareKind.of('dog'), isNot(contains(CareKind.litter)));
    expect(CareKind.of('cat'), contains(CareKind.litter));
    expect(CareKind.of('cat'), isNot(contains(CareKind.bath)));
    expect(CareKind.of('bird'), [CareKind.nails, CareKind.cage, CareKind.other]);
  });

  test('is the same once saved, and one from a later version still shows', () {
    final routine = _routine(
      kind: CareKind.other,
      name: 'Nettoyer les yeux',
      dueFrom: today,
      doneOn: today,
      doneBy: 'u1',
    );
    expect(CareRoutine.fromJson(routine.toJson()).toJson(), routine.toJson());
    expect(routine.label, 'Nettoyer les yeux');
    final later = CareRoutine.fromJson({..._routine(dueFrom: today).toJson(), 'kind': 'wings'});
    expect(later.kind, CareKind.other);
    expect(later.label, 'Soin');
  });

  group('as a reminder', () {
    DueItem reminder(CareRoutine routine) => DueItem.routine(routine, petName: 'Rex', now: now);

    test('is nothing to plan before its day', () {
      DueItem dueIn(int days) =>
          DueItem.routine(_routine(dueFrom: inDays(days)), petName: 'Rex');

      expect(dueIn(1).urgency, ReminderUrgency.soon);
      expect(dueIn(1).status, ReminderUrgency.later);
      expect(petStatus([dueIn(1)])?.label, 'À jour');
      expect(dueIn(0).status, ReminderUrgency.today);
      expect(dueIn(-3).status, ReminderUrgency.today);
      expect(petStatus([dueIn(-3)])?.label, 'À prévoir');
    });

    test('is done in one tap, once a day', () {
      final item = reminder(_routine(dueFrom: today));
      expect(settlesInOneTap(item), isTrue);
      expect(item.canBePostponed, isTrue);
      expect(item.isReady, isTrue);
      expect(reminder(_routine(dueFrom: today, doneOn: today)).isReady, isFalse);
    });

    test('is never late as a vaccine is', () {
      final due = inDays(-3);
      final item = DueItem.routine(_routine(dueFrom: due), petName: 'Rex');
      expect(item.urgency, ReminderUrgency.today);
      expect(item.status, isNot(ReminderUrgency.overdue));
      expect(dueLabel(item), 'Prévu il y a 3 jours');
      expect(shortDueLabel(item), isNot(contains('retard')));
      // What is really late comes first, then what was for today.
      final items = sortUpcoming([
        DueItem.routine(_routine(dueFrom: inDays(-60)), petName: 'Rex'),
        dueItem('Rage', inDays(-1)),
        dueItem('Collier', inDays(1)),
      ]);
      expect([for (final item in items) item.label], ['Rage', 'Griffes', 'Collier']);
    });

    test('is announced without a word about being late', () {
      final item = reminder(_routine(dueFrom: today.add(const Duration(days: 1))));
      final notices = noticesOf([item], const NoticeChoices(), now: now);
      expect([for (final notice in notices) notice.lines.single], [
        'Griffes',
        'Prévu il y a 3 jours : Griffes',
      ]);
    });

    test('its notification is not about the next time', () {
      final item = reminder(_routine(dueFrom: today));
      final tap = NoticeTap.parse(
        action: 'done',
        payload: NoticeTap.payloadOf([(item: item, dose: null)]),
      )!;
      expect(tap.isAbout(item), isTrue);
      expect(tap.isAbout(reminder(_routine(dueFrom: today, doneOn: today))), isFalse);
    });

    test('only what cannot wait is asked of whoever keeps the pet', () {
      List<({String label, String? when})> asked(CareRoutine routine, {DateTime? from}) => [
        for (final task in careTasks(
          reminders: [reminder(routine)],
          treatments: const [],
          now: now,
          from: from ?? today,
          until: DateTime(2026, 12, 31),
        ))
          (label: task.label, when: task.when),
      ];

      const weekly = (every: 1, unit: CareUnit.week);
      expect(asked(_routine(dueFrom: today)), isEmpty);
      expect(
        asked(_routine(kind: CareKind.litter, rhythm: weekly, dueFrom: DateTime(2026, 12, 20))),
        [(label: 'Litière', when: 'Chaque semaine')],
      );
      expect(
        asked(_routine(kind: CareKind.litter, rhythm: weekly, dueFrom: DateTime(2026, 12, 28))),
        [(label: 'Litière', when: 'Chaque semaine, à partir du lundi 28 décembre')],
      );
      expect(
        asked(_routine(kind: CareKind.litter, rhythm: weekly, dueFrom: DateTime(2027, 1, 2))),
        isEmpty,
      );
    });
  });
}
