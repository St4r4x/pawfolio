import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/care_sheet.dart';
import 'package:pawfolio/food_bags.dart';
import 'package:pawfolio/insights.dart';
import 'package:pawfolio/models/food_bag.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/notices.dart';
import 'package:pawfolio/notifications/notice_tap.dart';
import 'package:pawfolio/push_notices.dart';
import 'package:pawfolio/reminders.dart';

import 'due_item.dart';

Pet _pet(String id, String name) => Pet(id: id, ownerId: 'u1', name: name, species: 'cat');

final _mia = (pet: _pet('p1', 'Mia'), grams: 50);
final _felix = (pet: _pet('p2', 'Félix'), grams: 70);

FoodSupply _supply({
  int left = 2000,
  required DateTime countedOn,
  List<Eater>? eaters,
}) => FoodSupply(
  FoodBag(
    petId: 'p1',
    others: const ['p2'],
    bagGrams: 3000,
    leftGrams: left,
    countedOn: countedOn,
  ),
  eaters ?? [_mia],
);

void main() {
  final now = DateTime(2026, 12, 24, 15);
  final today = DateTime(2026, 12, 24);

  group('a bag', () {
    test('lasts as long as there is enough for a whole day', () {
      expect(_supply(countedOn: today).emptyOn, DateTime(2027, 2, 2));
      expect(_supply(left: 99, countedOn: today).emptyOn, DateTime(2026, 12, 25));
      expect(_supply(left: 49, countedOn: today).emptyOn, today);
    });

    test('goes down faster for two', () {
      final shared = _supply(countedOn: today, eaters: [_mia, _felix]);
      expect(shared.gramsPerDay, 120);
      expect(shared.emptyOn, DateTime(2027, 1, 9));
      expect(shared.names, 'Mia et Félix');
    });

    test('empties a little every day, and never below nothing', () {
      expect(_supply(countedOn: DateTime(2026, 12, 14)).leftGrams(now: now), 1500);
      expect(_supply(countedOn: today).leftGrams(now: now), 2000);
      expect(_supply(countedOn: DateTime(2026, 6)).leftGrams(now: now), 0);
      // Counted by someone who is already tomorrow, on the other side of the world.
      expect(_supply(countedOn: DateTime(2026, 12, 25)).leftGrams(now: now), 2000);
    });

    test('says nothing of the day it ends when nobody is known to eat from it', () {
      final unknown = _supply(countedOn: DateTime(2026, 12, 14), eaters: const []);
      expect(unknown.emptyOn, isNull);
      expect(unknown.leftLabel(now: now), 'Il en reste 2\u00a0kg');
      expect(DueItem.bag(unknown, now: now), isNull);
    });

    test('that was just bought adds to what is left', () {
      final more = _supply(
        countedOn: DateTime(2026, 12, 14),
      ).counted(now: now, size: 4000, bought: 4000);
      expect(more.toJson(), {
        'pet_id': 'p1',
        'others': ['p2'],
        'bag_grams': 4000,
        'left_grams': 5500,
        'counted_on': '2026-12-24',
      });
    });
  });

  test('what is typed in kilograms', () {
    expect(parseFood('12'), 12000);
    expect(parseFood(' 1,5 '), 1500);
    expect(parseFood('0.4'), 400);
    for (final wrong in ['', 'douze', '0', '-3', '12000', 'Infinity', 'NaN']) {
      expect(parseFood(wrong), isNull, reason: wrong);
    }
    expect(parseFood('0', min: 0), 0);
  });

  test('what is shown of it', () {
    expect(foodLabel(850), '850\u00a0g');
    expect(foodLabel(3449), '3,4\u00a0kg');
    expect(foodLabel(12000), '12\u00a0kg');
  });

  group('the reminder to buy another one', () {
    DueItem? item(int days, {List<Eater>? eaters}) =>
        DueItem.bag(_supply(left: 50 * days, countedOn: today, eaters: eaters), now: now);

    test('comes a month ahead', () {
      expect(item(31), isNull);
      final due = item(30)!;
      expect(due.label, 'Croquettes à racheter');
      expect(due.dueDate, DateTime(2027, 1, 23));
      expect(due.recordId, 'p1');
      expect(dueLabel(due, now: now), 'Il en reste pour environ 30 jours');
      expect(shortDueLabel(due, now: now), 'Il en reste pour environ 30 jours');
      expect(doneLabel(due), 'Racheté');
      expect(due.canBePostponed, isFalse);
      expect(settlesInOneTap(due), isFalse);
    });

    test('goes away two weeks after the bag should be empty', () {
      DueItem? since(int days) => DueItem.bag(
        _supply(left: 0, countedOn: DateTime(2026, 12, 24 - days)),
        now: now,
      );
      expect(dueLabel(since(14)!, now: now), 'Le sac devrait être vide');
      expect(since(15), isNull);
    });

    test('is never late: a bag is only roughly empty', () {
      final empty = DueItem.bag(_supply(left: 0, countedOn: inDays(-3)))!;
      expect(empty.urgency, ReminderUrgency.today);
      expect(petStatus([empty])!.label, 'À prévoir');
      expect(shortDueLabel(empty), 'Le sac devrait être vide');
      // Nor does it come before what really is.
      final late = dueItem('Rage', inDays(-1));
      expect(sortUpcoming([empty, late]).first, late);
    });

    test('is for everyone who eats from it, but for the pet that is still there', () {
      final both = item(20, eaters: [_mia, _felix])!;
      expect((both.petId, both.petName), ('p1', 'Mia et Félix'));
      final alone = item(20, eaters: [_felix])!;
      expect((alone.petId, alone.petName, alone.recordId), ('p2', 'Félix', 'p1'));
    });

    test('is announced a week before, then two days before', () {
      final due = item(20)!;
      final notices = noticesOf([due], const NoticeChoices(), now: now);
      expect([for (final it in notices) (it.at, it.lines.single)], [
        (
          DateTime(2027, 1, 6, 9),
          'Croquettes à racheter, il en reste pour environ 7 jours',
        ),
        (
          DateTime(2027, 1, 11, 9),
          'Croquettes à racheter, il en reste pour environ 2 jours',
        ),
      ]);
    });

    test('is announced apart from what only concerns one of them', () {
      final both = item(20, eaters: [_mia, _felix])!;
      final vaccine = dueItem('Typhus', both.announcedOn.first, petName: 'Mia');
      final notices = noticesOf([both, vaccine], const NoticeChoices(), now: now);
      expect(
        {
          for (final it in notices)
            if (it.at == DateTime(2026, 12, 25, 9)) it.petName,
        },
        {'Mia et Félix', 'Mia'},
      );
    });

    test('tells the server which bag it was about', () {
      final [first, ...] = pushNotices([item(20)!], const NoticeChoices(), now: now);
      expect((first['parts'] as List).single, {
        'day': null,
        'text': 'Croquettes à racheter, il en reste pour environ 7 jours',
        'pet': 'p1',
        'source': 'food',
        'record': 'p1',
        'due': '2027-01-13',
        'number': null,
        'stock': 1000,
        'since': '2026-12-24',
      });
    });

    test('is found again from its notification', () {
      final due = item(20)!;
      final tap = NoticeTap.parse(
        action: NoticeAction.done.name,
        payload: NoticeTap.payloadOf([(item: due, dose: null)]),
      )!;
      expect(tap.isAbout(due), isTrue);
      expect(tap.isAbout(dueItem('Rage', due.dueDate, recordId: 'p1')), isFalse);
    });

    test('is not for whoever keeps the pet', () {
      expect(careTasks(reminders: [item(5)!], treatments: const [], now: now), isEmpty);
    });

    test('says who eats how much when it is held down', () {
      final both = item(20, eaters: [_mia, _felix])!;
      expect(
        [
          for (final (:label, :value) in reminderInsights(both, (
            vaccinations: const [],
            treatments: const [],
            vetVisits: const [],
            weights: const [],
            journal: const [],
            expenses: const [],
            heats: const [],
            ration: null,
            routines: const [],
            documents: const [],
            reminders: const [],
          ), now: now))
            '$label : $value',
        ],
        [
          'Reste : environ 1\u00a0kg',
          'Mia : 50\u00a0g par jour',
          'Félix : 70\u00a0g par jour',
          'Sac vide : vers le 1er janv.',
        ],
      );
    });
  });
}
