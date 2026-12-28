import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/notices.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/stock.dart';

const _morning = TimeOfDay(hour: 8, minute: 0);
const _evening = TimeOfDay(hour: 20, minute: 0);

Treatment _course({
  double? stock,
  double perDose = 1,
  String? amount = '1 comprimé',
  List<TimeOfDay> times = const [_morning, _evening],
  DateTime? lastDay,
  int? everyDays,
  Map<GivenDose, DoseTick> given = const {},
}) => Treatment(
  id: 't1',
  petId: 'p1',
  type: 'other',
  name: 'Apoquel',
  dateGiven: DateTime(2026, 12, 20),
  amount: amount,
  doseTimes: times,
  lastDay: lastDay,
  everyDays: everyDays,
  stock: stock,
  stockPerDose: perDose,
  given: given,
);

final _now = DateTime(2026, 12, 24, 9);

void main() {
  test('reads what is counted, and how much goes at a time, from the dose', () {
    for (final (amount, perDose, name) in const [
      ('1 comprimé', 1.0, 'comprimé'),
      ('2 comprimés', 2.0, 'comprimé'),
      ('1,5 comprimés', 1.5, 'comprimé'),
      ('½ comprimé', 0.5, 'comprimé'),
      ('1/2 comprimé', 0.5, 'comprimé'),
      ('1 ½ comprimé', 1.5, 'comprimé'),
      ('un demi-comprimé', 0.5, 'comprimé'),
      ('Un comprimé', 1.0, 'comprimé'),
      ('1 comprimé et demi', 1.5, 'comprimé'),
      ("la moitié d'un comprimé", 0.5, 'comprimé'),
      ('¼ de comprimé', 0.25, 'comprimé'),
      ('un quart de comprimé', 0.25, 'comprimé'),
      ('1 cp matin et soir', 1.0, 'comprimé'),
      ('2,5 ml', 2.5, 'ml'),
      ('0.4ml', 0.4, 'ml'),
      ('1 gélule', 1.0, 'gélule'),
      ('1 sachet', 1.0, 'sachet'),
      // A box says how many tablets it has, not how many milligrams.
      ('16 mg', 1.0, null),
      ('5 gouttes', 1.0, null),
      ('1 à 2 comprimés', 1.0, null),
      ('2 fois par jour', 1.0, null),
      ('selon le poids', 1.0, null),
      ('0 comprimé', 1.0, null),
      ('', 1.0, null),
      (null, 1.0, null),
    ]) {
      expect(stockUnitOf(amount), (perDose: perDose, name: name), reason: amount);
    }
  });

  test('says how much is left, in one or several', () {
    expect(_course(stock: 6).stockLabel, 'Il reste 6 comprimés');
    expect(_course(stock: 1.5).stockLabel, 'Il reste 1,5 comprimé');
    expect(_course(stock: 24, amount: '2,5 ml').stockLabel, 'Il reste 24 ml');
    expect(_course(stock: 5, amount: null).stockLabel, 'Il reste 5 prises');
    expect(_course(stock: 0).stockLabel, "Il n'en reste plus");
    expect(_course().stockLabel, isNull);
  });

  test('a quantity is typed with a comma or a dot, and fits the database', () {
    expect(parseQuantity('12'), 12);
    expect(parseQuantity(' 2,5 '), 2.5);
    expect(parseQuantity('0'), 0);
    for (final wrong in ['', 'douze', '-1', '10000', 'NaN']) {
      expect(parseQuantity(wrong), isNull, reason: wrong);
    }
  });

  group('the first dose there is none left for', () {
    DateTime? missing(Treatment course, {DateTime? now}) => course.firstMissing(now: now ?? _now)?.at;

    test('comes after as many as there are', () {
      expect(missing(_course(stock: 6)), DateTime(2026, 12, 27, 8));
      expect(missing(_course(stock: 5)), DateTime(2026, 12, 26, 20));
      expect(missing(_course(stock: 0)), DateTime(2026, 12, 24, 8));
      expect(missing(_course(stock: 3, perDose: 0.5)), DateTime(2026, 12, 27, 8));
      // Half a tablet when it takes a whole one.
      expect(missing(_course(stock: 0.5)), DateTime(2026, 12, 24, 8));
      // Two thirds at a time, as the database rounds them.
      expect(missing(_course(stock: 2, perDose: 0.67)), DateTime(2026, 12, 25, 20));
    });

    test('does not count again those given today', () {
      final given = {(day: DateTime(2026, 12, 24), number: 0): (by: null, at: null, sitter: null)};
      expect(missing(_course(stock: 5, given: given)), DateTime(2026, 12, 27, 8));
    });

    test('is further when it skips days', () {
      final course = _course(stock: 3, times: const [_morning], everyDays: 2);
      expect(missing(course), DateTime(2026, 12, 30, 8));
    });

    test('is none when there is enough until the end, or when nobody counts', () {
      final last = DateTime(2026, 12, 26);
      expect(missing(_course(stock: 6, lastDay: last)), isNull);
      expect(missing(_course(stock: 5, lastDay: last)), DateTime(2026, 12, 26, 20));
      expect(missing(_course(stock: 9999)), isNull);
      expect(missing(_course()), isNull);
    });
  });

  group('the reminder to buy some', () {
    DueItem? restock(double stock) =>
        DueItem.restock(_course(stock: stock), petName: 'Rex', now: _now);

    test('is there a month ahead, and says for how long there is enough', () {
      expect(restock(70), isNull);
      final item = restock(10)!;
      expect((item.title, item.source), ('Apoquel à racheter', ReminderSource.stock));
      expect(item.dueDate, DateTime(2026, 12, 29));
      expect(dueLabel(item, now: _now), 'Il en reste pour 5 jours');
      expect(dueLabel(restock(2)!, now: _now), 'À racheter pour demain');
      expect(dueLabel(restock(1)!, now: _now), "Il n'en reste plus assez");
    });

    test('can neither wait nor be settled without saying how much was bought', () {
      final item = restock(10)!;
      expect(item.canBePostponed, isFalse);
      expect(settlesInOneTap(item), isFalse);
      expect(doneLabel(item), 'Racheté');
    });

    test('is announced a week before, then two days before', () {
      final notices = noticesOf([restock(40)!], const NoticeChoices(), now: _now);
      expect(
        [for (final notice in notices) (notice.at, notice.lines.single)],
        [
          (DateTime(2027, 1, 6, 9), 'Apoquel à racheter, il en reste pour 7 jours'),
          (DateTime(2027, 1, 11, 9), 'Apoquel à racheter, il en reste pour 2 jours'),
        ],
      );
    });
  });
}
