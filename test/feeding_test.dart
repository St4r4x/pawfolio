import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/feeding.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/ration.dart';
import 'package:pawfolio/weights.dart';

final _now = DateTime(2026, 12, 24);

Pet _pet({
  String species = 'dog',
  int? months = 60,
  bool? neutered = true,
  WeightRange? target,
}) => Pet(
  id: 'p1',
  ownerId: 'u1',
  name: 'Rex',
  species: species,
  neutered: neutered,
  targetWeight: target,
  birthDate: months == null ? null : DateTime(_now.year, _now.month - months, _now.day),
);

Ration _ration({
  PetFood food = PetFood.dry,
  int? dryKcal = 380,
  int? wetKcal = 85,
  int? wetGrams,
  int meals = 2,
  int adjustment = 0,
  PetActivity? activity = PetActivity.normal,
  String? name,
}) => Ration(
  petId: 'p1',
  food: food,
  meals: meals,
  dryKcal: dryKcal,
  wetKcal: wetKcal,
  wetGrams: wetGrams,
  activity: activity,
  adjustment: adjustment,
  foodName: name,
);

void main() {
  /// How many times what a body burns at rest: what the manuals give.
  double timesRest(Pet pet, {PetActivity? activity}) =>
      dailyNeed(pet, 1, activity: activity, now: _now)! / 70;

  test('a need follows the weight, but not in proportion', () {
    // 70 × 10^0.75 = 393.6
    expect(dailyNeed(_pet(), 10, now: _now), closeTo(393.6 * 1.6, 1));
    expect(dailyNeed(_pet(), 20, now: _now), closeTo(662 * 1.6, 1));
  });

  test('a puppy and a kitten need more, less and less as they grow', () {
    expect(
      [for (final months in [2, 3, 4, 5, 6, 11, 12]) timesRest(_pet(months: months))],
      [3, 3, 2.5, 2.5, 2, 2, closeTo(1.6, 1e-9)],
    );
    expect(
      [
        for (final months in [2, 4, 8, 9, 11, 12])
          timesRest(_pet(species: 'cat', months: months)),
      ],
      [2.5, 2, 2, 1.6, 1.6, closeTo(1.2, 1e-9)],
    );
    // Moving, or being neutered, makes no difference yet.
    expect(
      timesRest(_pet(months: 6, neutered: false), activity: PetActivity.active),
      timesRest(_pet(months: 6)),
    );
  });

  test('an adult needs more when it moves, and when it is not neutered', () {
    expect(timesRest(_pet(), activity: PetActivity.calm), closeTo(1.4, 1e-9));
    expect(timesRest(_pet(neutered: false)), closeTo(1.8, 1e-9));
    expect(timesRest(_pet(neutered: false), activity: PetActivity.active), closeTo(2, 1e-9));
    expect(timesRest(_pet(species: 'cat'), activity: PetActivity.calm), closeTo(1, 1e-9));
    expect(timesRest(_pet(species: 'cat', neutered: false)), closeTo(1.4, 1e-9));
    // Not known: as if it were, rather than too much.
    expect(timesRest(_pet(neutered: null)), timesRest(_pet()));
  });

  test('an old dog needs less, not an old cat', () {
    expect(timesRest(_pet(months: 95)), closeTo(1.6, 1e-9));
    expect(timesRest(_pet(months: 96)), closeTo(1.4, 1e-9));
    expect(timesRest(_pet(species: 'cat', months: 150)), closeTo(1.2, 1e-9));
  });

  // In kcal for each kg^0.75, or kg^0.67 for a cat: what European pets were seen to need.
  test('stays within what FEDIAF gives', () {
    double perMetabolicKg(Pet pet, PetActivity activity) =>
        dailyNeed(pet, 1, activity: activity, now: _now)!;
    for (final neutered in [true, false]) {
      final adult = _pet(neutered: neutered);
      final old = _pet(months: 120, neutered: neutered);
      for (final activity in PetActivity.values) {
        expect(perMetabolicKg(adult, activity), inInclusiveRange(95, 140));
        expect(perMetabolicKg(old, activity), inInclusiveRange(80, 126));
      }
    }
  });

  test('one that is not weaned, or of another species, is not fed by the app', () {
    expect(dailyNeed(_pet(months: 1), 2, now: _now), isNull);
    expect(isWeaned(_pet(months: 1), now: _now), isFalse);
    expect(isWeaned(_pet(months: null), now: _now), isTrue);
    expect(dailyNeed(_pet(species: 'rabbit'), 2, now: _now), isNull);
    expect(canBeFed(_pet(species: 'rabbit')), isFalse);
    expect(canBeFed(_pet(species: 'cat')), isTrue);
  });

  test('without an age, as an adult', () {
    expect(timesRest(_pet(months: null)), timesRest(_pet()));
  });

  test('feeds an adult for the weight it should have', () {
    final pet = _pet(target: (min: 30, max: 32));
    expect([for (final kg in [28.0, 31.0, 36.0]) fedWeight(pet, kg, now: _now)], [30, 31, 32]);
    // The target of a young one is for later.
    expect(fedWeight(_pet(months: 5, target: (min: 30, max: 32)), 15, now: _now), 15);
  });

  group('the bowl', () {
    DailyRation of(Ration ration, {Pet? pet, double kg = 32}) =>
        DailyRation.of(pet ?? _pet(), ration, kg, now: _now)!;

    test('is the same at each meal, and they add up to the day', () {
      final daily = of(_ration());
      // 1507 kcal, 397 g.
      expect(daily.amountLabel, '400\u00a0g de croquettes');
      expect(daily.mealsLabel, 'en 2 repas de 200\u00a0g');
      expect(daily.kcalLabel, '1\u00a0510\u00a0kcal');
      expect(daily.treatsLabel, '150\u00a0kcal');
      expect(of(_ration(meals: 1)).mealsLabel, 'en un repas');
      expect(of(_ration(meals: 3)).amountLabel, '390\u00a0g de croquettes');
    });

    test('is weighed to the gram for a cat', () {
      final daily = of(
        _ration(activity: PetActivity.calm),
        pet: _pet(species: 'cat'),
        kg: 4,
      );
      // 198 kcal, 52 g.
      expect(daily.amountLabel, '52\u00a0g de croquettes');
      expect(daily.mealsLabel, 'en 2 repas de 26\u00a0g');
      expect(daily.treatsLabel, '20\u00a0kcal');
    });

    test('holds wet food, or some with dry food to make up the rest', () {
      final cat = _pet(species: 'cat');
      expect(
        of(_ration(food: PetFood.wet, wetKcal: 80), pet: cat, kg: 4).amountLabel,
        '300\u00a0g de pâtée',
      );
      final both = of(_ration(food: PetFood.both, wetGrams: 85), pet: cat, kg: 4);
      // 238 kcal, of which 72 from wet food.
      expect(both.amountLabel, '85\u00a0g de pâtée et 44\u00a0g de croquettes');
      expect(both.mealsLabel, 'en 2 repas');
      final enough = of(_ration(food: PetFood.both, wetGrams: 400), pet: cat, kg: 4);
      expect(enough.amountLabel, '400\u00a0g de pâtée');
      expect(enough.dry, 0);
    });

    test('goes by an average when the bag does not say, and tells', () {
      expect(of(_ration()).isAverage, isFalse);
      final daily = of(_ration(dryKcal: null));
      expect(daily.isAverage, isTrue);
      expect(daily.dry, 410);
      // What isn't in the bowl doesn't matter.
      expect(of(_ration(food: PetFood.wet, dryKcal: null)).isAverage, isFalse);
    });

    test('follows what its people found out', () {
      expect(of(_ration(adjustment: -10)).dry, 360);
      expect(of(_ration(adjustment: 10)).dry, 440);
    });

    test('is told to whoever feeds the pet', () {
      final ration = _ration(name: 'Medium Adult');
      expect(
        feedingLabel(ration, of(ration)),
        '400\u00a0g de croquettes par jour (Medium Adult), en 2 repas de 200\u00a0g',
      );
    });
  });

  test('as many meals as usual at its age', () {
    expect(
      [for (final months in [2, 4, 6, 12, null]) usualMeals(_pet(months: months), now: _now)],
      [4, 3, 2, 2, 2],
    );
    expect(usualMeals(_pet(species: 'cat', months: 8), now: _now), 3);
  });

  test('a weight gets old sooner while the pet grows', () {
    final weighedOn = DateTime(2026, 11, 24);
    expect(isWeighingOld(weighedOn, _pet(months: 5), now: _now), isTrue);
    expect(isWeighingOld(weighedOn, _pet(), now: _now), isFalse);
    expect(isWeighingOld(DateTime(2026, 8, 1), _pet(), now: _now), isTrue);
  });

  test('reads kcal for 100 g or for a kilogram', () {
    expect(parseKcal('372', dryKcalRange), 372);
    expect(parseKcal(' 3 720 ', dryKcalRange), 372);
    expect(parseKcal('88,5', wetKcalRange), 89);
    expect(parseKcal('885', wetKcalRange), 89);
    for (final wrong in ['', 'beaucoup', '20', '900', '-370']) {
      expect(parseKcal(wrong, dryKcalRange), isNull, reason: wrong);
    }
  });

  test('works out kcal from the label', () {
    // Dry food that says 364 by a more precise method, and wet food that says 89.
    expect(kcalFromLabel(protein: 44, fat: 13.5, fibre: 5, ash: 9, water: 8), 341);
    expect(kcalFromLabel(protein: 11.5, fat: 4, fibre: 0.5, ash: 2, water: 79), 85);
    expect(kcalFromLabel(protein: 60, fat: 30, fibre: 5, ash: 5, water: 10), isNull);
    expect(kcalFromLabel(protein: -5, fat: 30, fibre: 5, ash: 5, water: 10), isNull);
  });

  test('a ration reads what it writes, and what a later version may add', () {
    final json = _ration(
      food: PetFood.both,
      wetGrams: 85,
      adjustment: -5,
      name: 'Medium Adult',
    ).toJson();
    expect(json, {
      'pet_id': 'p1',
      'food': 'both',
      'food_name': 'Medium Adult',
      'dry_kcal': 380,
      'wet_kcal': 85,
      'wet_grams': 85,
      'activity': 'normal',
      'meals': 2,
      'adjustment': -5,
    });
    expect(Ration.fromJson(json).toJson(), json);
    final later = Ration.fromJson({...json, 'food': 'raw', 'activity': 'olympic'});
    expect((later.food, later.activity), (PetFood.dry, null));
    expect(Ration.fromJson(json).adjustedTo(10).toJson(), {...json, 'adjustment': 10});
  });
}
