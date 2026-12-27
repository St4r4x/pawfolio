import '../date_only.dart';

/// A bag of dry food, and what was left of it the last time somebody looked. How long it lasts
/// is worked out from what the pets that eat from it are given: see food_bags.dart.
class FoodBag {
  const FoodBag({
    required this.petId,
    required this.bagGrams,
    required this.leftGrams,
    required this.countedOn,
    this.others = const [],
  });

  /// The pet it was bought for. A pet has one at most.
  final String petId;

  /// The other pets that eat from it. Some may be gone since.
  final List<String> others;

  /// What it weighs when it is full.
  final int bagGrams;

  /// How much there was on [countedOn], before that day's meals.
  final int leftGrams;
  final DateTime countedOn;

  bool feeds(String petId) => petId == this.petId || others.contains(petId);

  factory FoodBag.fromJson(Map<String, dynamic> json) => FoodBag(
    petId: json['pet_id'] as String,
    others: (json['others'] as List).cast<String>(),
    bagGrams: json['bag_grams'] as int,
    leftGrams: json['left_grams'] as int,
    countedOn: DateTime.parse(json['counted_on'] as String),
  );

  Map<String, dynamic> toJson() => {
    'pet_id': petId,
    'others': others,
    'bag_grams': bagGrams,
    'left_grams': leftGrams,
    'counted_on': dateOnly(countedOn),
  };
}
