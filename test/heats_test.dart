import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/heats.dart';
import 'package:pawfolio/models/heat.dart';
import 'package:pawfolio/models/pet.dart';

Heat _heat(DateTime start, {DateTime? end}) =>
    Heat(id: '$start', petId: 'p1', startedOn: start, endedOn: end);

Pet _pet({String species = 'dog', String? sex = 'female', bool? neutered}) =>
    Pet(id: 'p1', ownerId: 'u1', name: 'Nala', species: species, sex: sex, neutered: neutered);

void main() {
  test('only a female dog or cat that may not be neutered', () {
    expect(canBeInHeat(_pet()), isTrue);
    expect(canBeInHeat(_pet(species: 'cat', neutered: false)), isTrue);
    expect(canBeInHeat(_pet(neutered: true)), isFalse);
    expect(canBeInHeat(_pet(sex: 'male')), isFalse);
    expect(canBeInHeat(_pet(sex: null)), isFalse);
    expect(canBeInHeat(_pet(species: 'rabbit')), isFalse);
  });

  test('goes on until someone says it is over, or for four weeks', () {
    final heat = _heat(DateTime(2026, 6, 3));
    expect(heat.isUnderWay(now: DateTime(2026, 6, 3)), isTrue);
    expect(heat.isUnderWay(now: DateTime(2026, 6, 30, 23)), isTrue);
    expect(heat.isUnderWay(now: DateTime(2026, 7)), isFalse);
    final over = _heat(DateTime(2026, 6, 3), end: DateTime(2026, 6, 20));
    expect(over.isUnderWay(now: DateTime(2026, 6, 20)), isFalse);
  });

  test('is watched for two months after its end', () {
    final heat = _heat(DateTime(2026, 6, 3), end: DateTime(2026, 6, 20));
    expect(heat.isRecent(now: DateTime(2026, 6, 20)), isTrue);
    expect(heat.isRecent(now: DateTime(2026, 8, 19)), isTrue);
    expect(heat.isRecent(now: DateTime(2026, 8, 20)), isFalse);
    // Not said to be over: from its start.
    expect(_heat(DateTime(2026, 6, 3)).isRecent(now: DateTime(2026, 7, 10)), isTrue);
    expect(_heat(DateTime(2026, 6, 3)).isRecent(now: DateTime(2026, 6, 10)), isFalse);
  });

  test('says when, and for how long', () {
    final now = DateTime(2026, 12, 24);
    expect(
      _heat(DateTime(2026, 6, 3), end: DateTime(2026, 6, 20)).periodLabel(now: now),
      'du 3 juin au 20 juin 2026',
    );
    expect(
      _heat(DateTime(2025, 12, 28), end: DateTime(2026, 1, 12)).periodLabel(now: now),
      'du 28 déc. 2025 au 12 janv. 2026',
    );
    expect(
      _heat(DateTime(2026, 6, 3), end: DateTime(2026, 6, 3)).periodLabel(now: now),
      'le 3 juin 2026',
    );
    expect(_heat(DateTime(2026, 6, 3)).periodLabel(now: now), 'à partir du 3 juin 2026');
    expect(_heat(DateTime(2026, 12, 20)).periodLabel(now: now), 'depuis le 20 déc. 2026');
    expect(_heat(DateTime(2026, 6, 3), end: DateTime(2026, 6, 20)).lengthLabel, '18 jours');
    expect(_heat(DateTime(2026, 6, 3), end: DateTime(2026, 6, 3)).lengthLabel, '1 jour');
    expect(_heat(DateTime(2026, 6, 3)).lengthLabel, isNull);
  });

  group('the next one', () {
    final now = DateTime(2026, 12, 24);

    test('is the average of dogs away from the only one noted', () {
      final next = nextHeat([_heat(DateTime(2026, 10, 28))], now: now)!;
      expect((next.around, next.from), (DateTime(2027, 5, 26), 0));
      expect(nextHeat(const [], now: now), isNull);
    });

    test('follows her own rhythm once there are two', () {
      // 200 then 190 days.
      final next = nextHeat([
        _heat(DateTime(2026, 10, 1)),
        _heat(DateTime(2026, 3, 15)),
        _heat(DateTime(2025, 9, 6)),
      ], now: now)!;
      expect((next.gap, next.from), (195, 2));
      expect(aroundLabel(next.around, now: now), 'vers avril 2027');
    });

    test('leaves out the same one noted twice, and the gap where one is missing', () {
      final next = nextHeat([
        _heat(DateTime(2026, 10, 10)),
        _heat(DateTime(2026, 10, 1)),
        _heat(DateTime(2025, 1, 1)),
      ], now: now)!;
      expect((next.gap, next.from), (210, 0));
    });

    test('is late, then forgotten', () {
      final heats = [_heat(DateTime(2026, 3, 1)), _heat(DateTime(2025, 9, 1))];
      expect(aroundLabel(nextHeat(heats, now: now)!.around, now: now), 'depuis août 2026');
      expect(nextHeat(heats, now: DateTime(2027, 3)), isNull);
      expect(aroundLabel(DateTime(2026, 12, 2), now: now), 'ce mois-ci');
    });
  });

  test('reads what it writes', () {
    final json = _heat(DateTime(2026, 6, 3), end: DateTime(2026, 6, 20)).toInsertJson();
    expect(json['ended_on'], '2026-06-20');
    expect(Heat.fromJson(json).toInsertJson(), json);
    expect(Heat.fromJson({...json, 'ended_on': null}).endedOn, isNull);
  });
}
