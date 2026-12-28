import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/expense.dart';
import 'package:pawfolio/models/food_bag.dart';
import 'package:pawfolio/models/ration.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/repositories/change.dart';
import 'package:pawfolio/repositories/offline_copies.dart';
import 'package:pawfolio/repositories/pending_rows.dart';

void main() {
  final now = DateTime(2026, 12, 26, 9);

  Rows shown(
    String name,
    Rows rows,
    List<Change> pending, {
    Map<String, Rows> copies = const {},
  }) => withPending(name, rows, pending, copies: () => copies, now: now);

  List<Object?> ids(Rows rows) => [for (final row in rows) row['id']];

  Map<String, dynamic> weight(String id, String day, {String petId = 'p1'}) =>
      WeightEntry(id: id, petId: petId, weightKg: 12, recordedAt: DateTime.parse(day))
          .toInsertJson();

  group('a list of records', () {
    final rows = [weight('w2', '2026-11-01'), weight('w1', '2026-10-01')];

    test('is the same without anything about it', () {
      for (final pending in <List<Change>>[
        [],
        [Change.delete('expenses', {'id': 'w1'})],
        [Change.put('weight_entries', weight('w3', '2026-12-26', petId: 'p2'))],
        [Change.update('weight_entries', {'weight_kg': 3}, {'id': 'w9'})],
        [Change.delete('weight_entries', {'id': 'w9'})],
        [Change.give({'treatment_id': 'w1', 'day': '2026-12-26', 'number': 0})],
      ]) {
        expect(shown('weight_entries/p1', rows, pending), same(rows));
      }
    });

    test('has what was added, at its date', () {
      expect(
        ids(
          shown('weight_entries/p1', rows, [
            Change.put('weight_entries', weight('w3', '2026-12-26')),
            Change.put('weight_entries', weight('w4', '2026-10-15')),
          ]),
        ),
        ['w3', 'w2', 'w4', 'w1'],
      );
    });

    test('has it once when the server had heard of it', () {
      final again = shown('weight_entries/p1', rows, [
        Change.put('weight_entries', {...weight('w1', '2026-12-01'), 'weight_kg': 13}),
      ]);
      expect(ids(again), ['w1', 'w2']);
      expect(again.first['weight_kg'], 13);
    });

    test('has what was changed, then deleted', () {
      final update = Change.update('weight_entries', {'weight_kg': 11}, {'id': 'w1'});
      expect(shown('weight_entries/p1', rows, [update]).last['weight_kg'], 11);
      expect(rows.last['weight_kg'], 12);
      expect(
        ids(
          shown('weight_entries/p1', rows, [
            update,
            Change.delete('weight_entries', {'id': 'w1'}),
          ]),
        ),
        ['w2'],
      );
    });

    test('has the last one noted first, on the same day', () {
      Change expense(String id, int minute) => Change.fromJson({
        ...Change.put(
          'expenses',
          Expense(
            id: id,
            petId: 'p1',
            date: DateTime(2026, 12, 26),
            kind: ExpenseKind.food,
            price: 20,
          ).toInsertJson(),
        ).toJson(),
        'at': DateTime(2026, 12, 26, 8, minute).toIso8601String(),
      })!;
      expect(
        ids(shown('expenses/p1', const [], [expense('e1', 1), expense('e2', 2)])),
        ['e2', 'e1'],
      );
    });

    test('has the entries of the journal without a time last', () {
      Map<String, dynamic> entry(String id, String? time) => {
        'id': id,
        'pet_id': 'p1',
        'noted_on': '2026-12-26',
        'noted_at': time,
      };
      expect(
        ids(
          shown(
            'journal/p1',
            [entry('j2', '08:00:00'), entry('j1', null)],
            [Change.put('journal_entries', entry('j3', '09:30'))],
          ),
        ),
        ['j3', 'j2', 'j1'],
      );
    });
  });

  test('a pet has one ration', () {
    Ration ration(int meals) => Ration(petId: 'p1', food: PetFood.dry, meals: meals);
    final rows = [ration(2).toJson()];
    final changed = shown('rations/p1', rows, [Change.put('rations', ration(3).toJson())]);
    expect(Ration.fromJson(changed.single).meals, 3);
    expect(shown('rations/p1', rows, [Change.delete('rations', {'pet_id': 'p1'})]), isEmpty);
  });

  test('a bag of food is weighed up again, or forgotten', () {
    FoodBag bag(String petId, int left) => FoodBag(
      petId: petId,
      bagGrams: 3000,
      leftGrams: left,
      countedOn: DateTime(2026, 12, 24),
    );
    final rows = [bag('p1', 500).toJson(), bag('p2', 900).toJson()];
    Iterable<(String, int)> after(Change change) =>
        shown('food_bags', rows, [change]).map(FoodBag.fromJson).map((it) => (it.petId, it.leftGrams));
    expect(
      after(Change.put('food_bags', bag('p1', 3500).toJson())),
      unorderedEquals([('p1', 3500), ('p2', 900)]),
    );
    expect(after(Change.delete('food_bags', {'pet_id': 'p1'})), [('p2', 900)]);
  });

  test('a pet has what was changed about it', () {
    final rows = [
      {'id': 'p1', 'name': 'Rex', 'meals': null},
      {'id': 'p2', 'name': 'Mia', 'meals': null},
    ];
    final changed = shown('pets', rows, [
      Change.update('pets', {'meals': 'Croquettes'}, {'id': 'p2'}),
    ]);
    expect([for (final row in changed) row['meals']], [null, 'Croquettes']);
  });

  group('a treatment over several days', () {
    Map<String, dynamic> course(String id, {List<int> weekdays = const [], DateTime? lastDay}) =>
        Treatment(
          id: id,
          petId: 'p1',
          type: 'other',
          name: 'Cardalis',
          dateGiven: DateTime(2026, 12, 20),
          doseTimes: const [TimeOfDay(hour: 8, minute: 0)],
          weekdays: weekdays,
          lastDay: lastDay,
          stock: 5,
          stockPerDose: 0.5,
        ).toInsertJson();
    const dose = {'treatment_id': 't1', 'day': '2026-12-26', 'number': 0};
    final give = Change.give(dose).signed('u1');
    final takeBack = Change.delete(Change.dosesTable, dose);

    test('counts the doses ticked, and what is left of it', () {
      final given = shown('courses', [course('t1')], [give]);
      expect(Treatment.fromJson(given.single).given, {
        (day: DateTime(2026, 12, 26), number: 0): (by: 'u1', at: give.at, sitter: null),
      });
      expect(given.single['stock'], 4.5);

      expect(shown('treatments/p1', given, [give]), same(given));
      final back = shown('treatments/p1', given, [takeBack]);
      expect(Treatment.fromJson(back.single).given, isEmpty);
      expect(back.single['stock'], 5);
      expect(shown('treatments/p1', back, [takeBack]), same(back));
    });

    test('never has less than nothing left', () {
      final last = {...course('t1'), 'stock': 0.25};
      expect(shown('courses', [last], [give]).single['stock'], 0);
      final uncounted = {...course('t1'), 'stock': null};
      expect(shown('courses', [uncounted], [give]).single['stock'], isNull);
    });

    test('keeps the tick of someone else when mine is taken back', () {
      final theirs = shown('courses', [course('t1')], [Change.give(dose).signed('u2')]);
      expect(shown('courses', theirs, [give, takeBack.onlyBy('u1')]), same(theirs));
      expect(
        Treatment.fromJson(
          shown('courses', [course('t1')], [give, takeBack.onlyBy('u1')]).single,
        ).given,
        isEmpty,
      );
    });

    test('is in the reminders of doses while it lasts', () {
      Change put(Map<String, dynamic> row) => Change.put('treatments', row);
      expect(
        ids(
          shown('courses', const [], [
            put(course('t1')),
            put(course('t2', weekdays: [1])),
            put(course('t3', lastDay: DateTime(2026, 12, 25))),
            put(course('t4', lastDay: DateTime(2026, 12, 24))),
            put({...course('t5'), 'dose_times': null}),
          ]),
        ),
        ['t3', 't2', 't1'],
      );
    });
  });

  group('what is due', () {
    Map<String, dynamic> rabies(String id, String day, {String? due, String name = 'Rage'}) =>
        Vaccination(
          id: id,
          petId: 'p1',
          name: name,
          dateAdministered: DateTime.parse(day),
          nextDueDate: due == null ? null : DateTime.parse(due),
        ).toInsertJson();
    Map<String, dynamic> due(String id, String date, {String petId = 'p1', String? source}) => {
      'pet_id': petId,
      'label': 'Rage',
      'due_date': date,
      'due_time': null,
      'source': source ?? 'vaccination',
      'record_id': id,
      'amount': null,
    };

    List<(Object?, Object?)> reminders(Rows rows) => [
      for (final row in rows) (row['record_id'], row['due_date']),
    ];

    test('follows the records of the pet', () {
      final before = [
        due('v1', '2026-12-26'),
        due('v7', '2026-12-28', petId: 'p2'),
        due('t1', '2026-12-29', source: 'treatment'),
      ];
      final copies = {
        'vaccinations/p1': [rabies('v1', '2025-12-26', due: '2026-12-26')],
        'vaccinations/p2': [rabies('v7', '2025-12-28', due: '2026-12-28')],
      };
      List<(Object?, Object?)> after(List<Change> pending) =>
          reminders(shown('upcoming_reminders', before, pending, copies: copies));
      const others = [('v7', '2026-12-28'), ('t1', '2026-12-29')];

      expect(shown('upcoming_reminders', before, const [], copies: copies), same(before));
      expect(
        after([
          Change.renew('vaccinations', 'v1', rabies('v2', '2026-12-26', due: '2027-12-26')),
        ]),
        [...others, ('v2', '2027-12-26')],
      );
      expect(
        after([Change.update('vaccinations', {'snoozed_until': '2027-01-02'}, {'id': 'v1'})]),
        [...others, ('v1', '2027-01-02')],
      );
      expect(after([Change.delete('vaccinations', {'id': 'v1'})]), others);
      expect(
        after([
          Change.put(
            'vaccinations',
            rabies('v3', '2026-12-20', due: '2027-01-20', name: 'Leucose'),
          ),
        ]),
        [...others, ('v3', '2027-01-20'), ('v1', '2026-12-26')],
      );
    });

    test('is settled by a later record of the same name, once its day has come', () {
      List<(Object?, Object?)> of(Rows records) =>
          reminders(dueRows('vaccination', records, now: now));
      final old = rabies('v1', '2025-12-26', due: '2026-12-26');
      expect(of([old, rabies('v2', '2026-12-26', name: ' RAGE ')]), isEmpty);
      expect(of([old, rabies('v2', '2026-12-27')]), [('v1', '2026-12-26')]);
      expect(of([old, rabies('v2', '2025-12-26')]), [('v1', '2026-12-26')]);
      expect(of([old, rabies('v2', '2026-12-26', name: 'Leucose')]), [('v1', '2026-12-26')]);
    });

    test('never comes before it was due', () {
      final early = {...rabies('v1', '2025-12-26', due: '2026-12-26'), 'snoozed_until': '2026-12-01'};
      expect(dueRows('vaccination', [early], now: now).single['due_date'], '2026-12-26');
    });

    test('has every appointment, with its time', () {
      final visit = VetVisit(
        id: 'r1',
        petId: 'p1',
        visitDate: DateTime(2027, 1, 4),
        time: const TimeOfDay(hour: 10, minute: 30),
        reason: 'Contrôle',
      ).toInsertJson();
      final row = shown(
        'upcoming_reminders',
        const [],
        [Change.put('vet_visits', visit)],
        copies: const {'vet_visits/p1': []},
      ).single;
      expect(row, {
        'pet_id': 'p1',
        'label': 'Contrôle',
        'due_date': '2027-01-04',
        'due_time': '10:30',
        'source': 'vet_visit',
        'record_id': 'r1',
        'amount': null,
      });
    });

    test('says how much of a treatment to give', () {
      final row = Treatment(
        id: 't1',
        petId: 'p1',
        type: 'dewormer',
        name: 'Milbemax',
        amount: '2 comprimés',
        dateGiven: DateTime(2026, 9, 26),
        nextDueDate: DateTime(2026, 12, 26),
      ).toInsertJson();
      expect(dueRows('treatment', [row], now: now).single['amount'], '2 comprimés');
    });
  });

  test('the next weighing counts from the one just noted', () {
    final pets = [
      {'id': 'p1', 'weigh_every': 'month', 'weighing_from': '2026-01-01'},
      {'id': 'p2', 'weigh_every': null, 'weighing_from': null},
    ];
    final copies = <String, Rows>{
      'pets': pets,
      'weight_entries/p1': [weight('w1', '2026-11-01')],
    };
    final before = [
      {
        ...pets.first,
        'weight_entries': [
          {'recorded_at': '2026-11-01'},
        ],
      },
    ];
    Object? last(Rows rows) => (rows.first['weight_entries'] as List).firstOrNull;

    final weighed = shown(
      'weighings',
      before,
      [Change.put('weight_entries', weight('w2', '2026-12-26'))],
      copies: copies,
    );
    expect(last(weighed), {'recorded_at': '2026-12-26'});

    final asked = shown('weighings', before, [
      Change.update('pets', {'weigh_every': 'week', 'weighing_from': '2026-12-26'}, {'id': 'p2'}),
      Change.update('pets', {'weigh_every': null, 'weighing_from': null}, {'id': 'p1'}),
    ], copies: copies);
    expect(asked, [
      {'id': 'p2', 'weigh_every': 'week', 'weighing_from': '2026-12-26', 'weight_entries': null},
    ]);
  });

  test('a meal and a routine noted without a connection show at once', () {
    Map<String, dynamic> meal(String id, String at) => {
      'id': id,
      'pet_id': 'p1',
      'kind': 'meal',
      'happened_at': at,
    };
    // The server writes its times in another way.
    final meals = [meal('m1', '2026-12-26T06:00:00+00:00')];
    expect(
      ids(shown('moments', meals, [Change.put('moments', meal('m2', '2026-12-26T07:30:00.000Z'))])),
      ['m2', 'm1'],
    );

    final done = shown(
      'care_routines',
      [
        {'id': 'c1', 'pet_id': 'p1', 'done_on': null},
      ],
      [
        Change.update('care_routines', {'done_on': '2026-12-26', 'done_by': 'u1'}, {'id': 'c1'}),
        Change.put('care_routines', {'id': 'c2', 'pet_id': 'p2'}),
      ],
    );
    expect(done.firstWhere((row) => row['id'] == 'c1')['done_on'], '2026-12-26');
    expect(done, hasLength(2));
  });
}
