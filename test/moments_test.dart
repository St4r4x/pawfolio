import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/moment.dart';
import 'package:pawfolio/moments.dart';

void main() {
  final now = DateTime(2026, 12, 24, 12);
  const names = {'u1': 'toi', 'u2': 'Alix'};

  Moment meal(DateTime at, {String? by, String petId = 'p1', MomentKind kind = MomentKind.meal}) =>
      Moment(id: '$petId $at', petId: petId, kind: kind, at: at, by: by);

  test('only a dog is taken out', () {
    expect(MomentKind.of('dog'), MomentKind.values);
    expect(MomentKind.of('cat'), [MomentKind.meal]);
  });

  test('says when, and who when there is someone to tell apart', () {
    String label(DateTime at, {String? by, Map<String, String> names = names}) =>
        momentLabel(meal(at, by: by), names, now: now);
    expect(label(DateTime(2026, 12, 24, 7, 40), by: 'u2'), 'à 7\u00a0h\u00a040, par Alix');
    expect(label(DateTime(2026, 12, 24, 7), by: 'u1', names: const {}), 'à 7\u00a0h');
    expect(label(DateTime(2026, 12, 23, 19, 30), by: 'u1'), 'hier à 19\u00a0h\u00a030, par toi');
    // Has left the household since.
    expect(label(DateTime(2026, 12, 21, 19), by: 'u9'), 'lundi à 19\u00a0h');
  });

  test('names whoever looked after it, who has no account', () {
    final moment = Moment(
      id: 'm1',
      petId: 'p1',
      kind: MomentKind.meal,
      at: DateTime(2026, 12, 24, 8),
      sitter: 'Léa',
    );
    expect(momentLabel(moment, names, now: now), 'à 8\u00a0h, par Léa');
    expect(momentLabel(moment, const {}, now: now), 'à 8\u00a0h, par Léa');
    expect(Moment.fromJson(moment.toJson())!.sitter, 'Léa');
    expect(moment.movedTo(now).sitter, 'Léa');
  });

  group('another meal', () {
    String? warning(List<DateTime> times, {int? meals}) => mealWarning(
      [for (final time in times) meal(time, by: 'u2')],
      names,
      petName: 'Rex',
      now: now,
      meals: meals,
    );

    test('is fine when the last one is far away', () {
      expect(warning([]), isNull);
      expect(warning([DateTime(2026, 12, 24, 8)]), isNull);
      expect(warning([DateTime(2026, 12, 23, 19)], meals: 1), isNull);
      // A walk is not a meal.
      expect(
        mealWarning(
          [meal(now, kind: MomentKind.walk)],
          names,
          petName: 'Rex',
          now: now,
        ),
        isNull,
      );
    });

    test('is one too many so soon after', () {
      expect(
        warning([DateTime(2026, 12, 24, 10)]),
        'Son dernier repas est noté à 10\u00a0h, par Alix.',
      );
      // Unless it eats all day long, as a kitten does.
      expect(warning([DateTime(2026, 12, 24, 10)], meals: 5), isNull);
      expect(warning([DateTime(2026, 12, 24, 11, 30)], meals: 5), isNotNull);
    });

    test('is one too many once it had them all', () {
      expect(
        warning([DateTime(2026, 12, 24, 8)], meals: 1),
        'Rex a déjà eu son repas du jour. Le dernier est noté à 8\u00a0h, par Alix.',
      );
      expect(
        warning([DateTime(2026, 12, 24, 8, 30), DateTime(2026, 12, 24, 5)], meals: 2),
        startsWith('Rex a déjà eu ses 2 repas du jour.'),
      );
    });
  });

  test('is saved in universal time, and read on the clock of the phone', () {
    final moment = meal(DateTime(2026, 12, 24, 7, 40), by: 'u1');
    expect(moment.toJson()['happened_at'], endsWith('Z'));
    expect(Moment.fromJson(moment.toJson())!.at, moment.at);
    expect(Moment.fromJson({...moment.toJson(), 'kind': 'nap'}), isNull);
  });

  test('those of a pet are told apart from the others', () {
    final all = [
      meal(DateTime(2026, 12, 24, 9), petId: 'p2'),
      meal(DateTime(2026, 12, 24, 8), kind: MomentKind.walk),
      meal(DateTime(2026, 12, 24, 7)),
      meal(DateTime(2026, 12, 23, 19)),
    ];
    final its = all.of('p1');
    expect(its, hasLength(3));
    expect(its.latest(MomentKind.meal)!.at.hour, 7);
    expect(its.countToday(MomentKind.meal, now: now), 1);
    expect(its.countToday(MomentKind.walk, now: now), 1);
  });
}
