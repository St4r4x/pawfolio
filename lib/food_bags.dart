import 'dart:math';

import 'formatting.dart';
import 'models/food_bag.dart';
import 'models/pet.dart';

/// A pet, and how much dry food it is given a day.
typedef Eater = ({Pet pet, int grams});

/// How long a bag of food lasts, with those who eat from it. All of it is worked out: a bowl
/// that is filled by eye, or some treats, and it is a few days off.
class FoodSupply {
  const FoodSupply(this.bag, this.eaters);

  final FoodBag bag;

  /// Those that are still there and whose ration is known, the bag's own pet first. Maybe
  /// none.
  final List<Eater> eaters;

  int get gramsPerDay => eaters.fold(0, (sum, eater) => sum + eater.grams);

  /// "Mia et Félix"
  String get names => listLabel([for (final eater in eaters) eater.pet.name]);

  /// The first day there isn't enough left for. Null when nobody is known to eat from it.
  DateTime? get emptyOn {
    if (gramsPerDay == 0) return null;
    final FoodBag(:countedOn, :leftGrams) = bag;
    return DateTime(countedOn.year, countedOn.month, countedOn.day + leftGrams ~/ gramsPerDay);
  }

  /// How much there should be, in grams.
  int leftGrams({DateTime? now}) =>
      max(0, bag.leftGrams - gramsPerDay * max(0, -daysUntil(bag.countedOn, now: now)));

  /// "Il en reste pour environ 12 jours"
  String leftLabel({DateTime? now}) => switch (emptyOn) {
    null => 'Il en reste ${foodLabel(leftGrams(now: now))}',
    final emptyOn => bagLeftLabel(daysUntil(emptyOn, now: now)),
  };

  /// The same bag with [bought] grams more, or [left] grams in all, as of today. [size] is
  /// what a full one weighs.
  FoodBag counted({
    required DateTime now,
    required int size,
    int? left,
    int bought = 0,
    List<String>? others,
  }) => FoodBag(
    petId: bag.petId,
    others: others ?? bag.others,
    bagGrams: size,
    leftGrams: (left ?? leftGrams(now: now)) + bought,
    countedOn: DateTime(now.year, now.month, now.day),
  );
}

/// How long a bag lasts, [days] before the first one without enough. A bag is never quite as
/// empty as it should be: it is only worth looking into.
String bagLeftLabel(int days) => switch (days) {
  <= 0 => 'Le sac devrait être vide',
  1 => 'À racheter pour demain',
  _ => 'Il en reste pour environ $days jours',
};

/// "3,4 kg", or "850 g" for what is left at the bottom.
String foodLabel(int grams) =>
    grams < 1000 ? '$grams\u00a0g' : '${decimal((grams / 100).round() / 10)}\u00a0kg';

/// What was typed in kilograms, in grams. Null when it isn't an amount, or not from [min] to
/// [max]: the smallest bags are 300 g, and nobody carries more than 50 kg.
int? parseFood(String text, {int min = 100, int max = 50000}) {
  final kilograms = double.tryParse(text.trim().replaceAll(',', '.'));
  if (kilograms == null || !kilograms.isFinite) return null;
  final grams = (kilograms * 1000).round();
  return grams >= min && grams <= max ? grams : null;
}
