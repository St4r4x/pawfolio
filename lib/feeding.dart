import 'dart:math';

import 'formatting.dart';
import 'models/pet.dart';
import 'models/ration.dart';
import 'weights.dart';

/// Who says so, and when it was last compared with them. The MSD Veterinary Manual gives how
/// many times the energy a body needs at rest each kind of pet spends; the ranges of FEDIAF,
/// for European pets, set the steps in between; Royal Canin Academy, how rich food is.
const feedingSources = 'Manuel vétérinaire MSD, FEDIAF, Royal Canin Academy';
const feedingCheckedOn = 'décembre 2026';

/// kcal in 100 g, when the bag doesn't say.
const averageDryKcal = 370;
const averageWetKcal = 90;

/// What can be typed as kcal for 100 g. Bags say from 280 to 480, tins from 70 to 130.
const dryKcalRange = (min: 200, max: 600);
const wetKcalRange = (min: 30, max: 250);

/// Whether the app knows how to feed it. Not a rabbit, which lives on hay.
bool canBeFed(Pet pet) => !pet.isInMemory && const {'dog', 'cat'}.contains(pet.species);

/// Its mother's milk, or a special one, before that.
bool isWeaned(Pet pet, {DateTime? now}) =>
    pet.birthDate == null || ageInMonths(pet.birthDate!, now: now) >= 2;

/// The weight to feed: what it should weigh rather than what it does, once grown. Feeding an
/// overweight pet for its weight keeps it there.
double fedWeight(Pet pet, double weightKg, {DateTime? now}) => switch (pet.targetWeight) {
  final target? when !isYoung(pet.birthDate, now: now) =>
    weightKg.clamp(target.min, target.max).toDouble(),
  _ => weightKg,
};

/// How many kcal a day a pet of [weightKg] needs, or null for one the app can't tell.
///
/// Where it isn't known whether a pet is neutered, as if it were: too much is the more common
/// mistake, and the harder to undo.
double? dailyNeed(Pet pet, double weightKg, {PetActivity? activity, DateTime? now}) {
  if (!isWeaned(pet, now: now)) return null;
  final months = pet.birthDate == null ? 12 : ageInMonths(pet.birthDate!, now: now);
  final habits =
      (pet.neutered == false ? 0.2 : 0) +
      switch (activity) {
        PetActivity.calm => -0.2,
        PetActivity.active => 0.2,
        PetActivity.normal || null => 0,
      };
  final timesRest = switch (pet.species) {
    'dog' => switch (months) {
      < 4 => 3.0,
      < 6 => 2.5,
      < 12 => 2.0,
      // An old dog needs less. An old cat doesn't: it often loses weight.
      _ => 1.6 + habits - (pet.lifeStage(now: now) == LifeStage.senior ? 0.2 : 0),
    },
    'cat' => switch (months) {
      < 4 => 2.5,
      < 9 => 2.0,
      < 12 => 1.6,
      _ => 1.2 + habits,
    },
    _ => null,
  };
  // What a body burns at rest, which doesn't double with its weight.
  return timesRest == null ? null : 70 * pow(weightKg, 0.75) * timesRest;
}

/// How much to give in a day, in grams.
class DailyRation {
  const DailyRation._({
    required this.kcal,
    required this.meals,
    required this.dry,
    required this.wet,
    required this.isAverage,
  });

  final double kcal;
  final int meals;

  /// Zero when there is none.
  final int dry;
  final int wet;

  /// Whether it goes by [averageDryKcal] or [averageWetKcal].
  final bool isAverage;

  /// Null for a pet the app can't tell about: see [dailyNeed].
  static DailyRation? of(Pet pet, Ration ration, double weightKg, {DateTime? now}) {
    final need = dailyNeed(
      pet,
      fedWeight(pet, weightKg, now: now),
      activity: ration.activity,
      now: now,
    );
    if (need == null) return null;
    final kcal = need * (100 + ration.adjustment) / 100;
    final dryKcal = ration.dryKcal ?? averageDryKcal;
    final wetKcal = ration.wetKcal ?? averageWetKcal;
    // The same in each bowl, so that the day is what the bowls add up to.
    int inBowls(int kcalIn100g) =>
        _weighable(kcal / kcalIn100g * 100 / ration.meals) * ration.meals;
    final wetGrams = ration.wetGrams ?? 0;
    final (dry, wet) = switch (ration.food) {
      PetFood.dry => (inBowls(dryKcal), 0),
      PetFood.wet => (0, inBowls(wetKcal)),
      PetFood.both => (
        _weighable(max(0, kcal - wetGrams * wetKcal / 100) / dryKcal * 100),
        wetGrams,
      ),
    };
    return DailyRation._(
      kcal: kcal,
      meals: ration.meals,
      dry: dry,
      wet: wet,
      isAverage:
          (ration.food != PetFood.wet && ration.dryKcal == null) ||
          (ration.food != PetFood.dry && ration.wetKcal == null),
    );
  }

  /// To the gram for a cat, to 5 g for a dog: the calculation isn't more precise.
  static int _weighable(double grams) =>
      grams < 100 ? grams.round() : (grams / 5).round() * 5;

  /// "420 g de croquettes", or "85 g de pâtée et 30 g de croquettes"
  String get amountLabel => listLabel([
    if (wet > 0) '$wet\u00a0g de pâtée',
    if (dry > 0) '$dry\u00a0g de croquettes',
  ]);

  /// "en 2 repas de 210 g". Without the grams when there is more than one thing to weigh.
  String get mealsLabel => switch (meals) {
    1 => 'en un repas',
    _ when dry > 0 && wet > 0 => 'en $meals repas',
    _ => 'en $meals repas de ${(dry + wet) ~/ meals}\u00a0g',
  };

  /// "1 520 kcal", rounded: it is worked out, not measured.
  String get kcalLabel => _kcal(kcal);

  /// The most that treats should weigh in the day, a tenth of it.
  String get treatsLabel => _kcal(kcal / 10);

  static String _kcal(double kcal) {
    final rounded = kcal < 100 ? kcal.round() : (kcal / 10).round() * 10;
    final digits = '$rounded'.replaceAllMapped(RegExp(r'(\d)(?=\d{3}$)'), (it) => '${it[1]}\u00a0');
    return '$digits\u00a0kcal';
  }
}

/// What to tell someone who feeds the pet: "420 g de croquettes par jour (Medium Adult), en 2
/// repas de 210 g".
String feedingLabel(Ration ration, DailyRation daily) => [
  '${daily.amountLabel} par jour',
  if (ration.foodName case final name?) ' ($name)',
  ', ${daily.mealsLabel}',
].join();

/// How often a pet usually eats at its age.
int usualMeals(Pet pet, {DateTime? now}) => switch (pet.birthDate) {
  null => 2,
  final birthDate => switch (ageInMonths(birthDate, now: now)) {
    < 4 => 4,
    < 6 => 3,
    < 12 when pet.species == 'cat' => 3,
    _ => 2,
  },
};

/// Whether [weighedOn] is too long ago to feed a pet from that weight.
bool isWeighingOld(DateTime weighedOn, Pet pet, {DateTime? now}) =>
    -daysUntil(weighedOn, now: now) > (isYoung(pet.birthDate, now: now) ? 21 : 120);

/// The kcal in 100 g of food typed in a field. A bag may give them for a kilogram: a number
/// that high can't be anything else. Null when it isn't one.
int? parseKcal(String text, ({int min, int max}) range) {
  final typed = double.tryParse(text.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.'));
  if (typed == null) return null;
  final kcal = (typed >= range.min * 10 ? typed / 10 : typed).round();
  return kcal >= range.min && kcal <= range.max ? kcal : null;
}

/// The kcal in 100 g of food from what every label has to say, in percent: Atwater's factors
/// for pets. What is left once all of it is counted is starch and sugar. Null when it can't
/// be right.
int? kcalFromLabel({
  required double protein,
  required double fat,
  required double fibre,
  required double ash,
  required double water,
}) {
  final starch = 100 - protein - fat - fibre - ash - water;
  if (starch < 0 || [protein, fat, fibre, ash, water].any((part) => part < 0)) return null;
  return (3.5 * protein + 8.5 * fat + 3.5 * starch).round();
}
