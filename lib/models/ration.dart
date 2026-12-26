/// What a pet is fed with, by its name in the database.
enum PetFood {
  dry('Croquettes'),
  wet('Pâtée'),
  both('Les deux');

  const PetFood(this.label);

  final String label;
}

/// How much an adult moves, by its name in the database.
enum PetActivity {
  calm(
    'Calme',
    dog: "Moins d'une heure de sortie par jour",
    cat: "Vit à l'intérieur, et dort beaucoup",
  ),
  normal(
    'Normale',
    dog: "D'une à trois heures de sortie par jour",
    cat: 'Joue tous les jours, ou sort un peu',
  ),
  active(
    'Intense',
    dog: 'Plus de trois heures par jour, ou du sport',
    cat: 'Dehors une grande partie de la journée',
  );

  const PetActivity(this.label, {required this.dog, required this.cat});

  final String label;
  final String dog;
  final String cat;

  /// What it looks like for this [species].
  String describe(String species) => species == 'cat' ? cat : dog;
}

/// What a dog or a cat eats. How much of it to give is worked out from this, its weight and
/// its age: see feeding.dart.
class Ration {
  const Ration({
    required this.petId,
    required this.food,
    required this.meals,
    this.foodName,
    this.dryKcal,
    this.wetKcal,
    this.wetGrams,
    this.activity,
    this.adjustment = 0,
  });

  final String petId;
  final PetFood food;
  final String? foodName;

  /// For 100 g. Null when it isn't known.
  final int? dryKcal;
  final int? wetKcal;

  /// How much wet food a day, with [PetFood.both] only: dry food makes up the rest.
  final int? wetGrams;

  /// Null for a young one, or when nobody said.
  final PetActivity? activity;

  /// How many times a day.
  final int meals;

  /// In percent, what its people found out: some need less than others of the same weight.
  final int adjustment;

  Ration adjustedTo(int percent) => Ration(
    petId: petId,
    food: food,
    meals: meals,
    foodName: foodName,
    dryKcal: dryKcal,
    wetKcal: wetKcal,
    wetGrams: wetGrams,
    activity: activity,
    adjustment: percent,
  );

  factory Ration.fromJson(Map<String, dynamic> json) => Ration(
    petId: json['pet_id'] as String,
    // A newer version of the app may know others.
    food: PetFood.values.where((it) => it.name == json['food']).firstOrNull ?? PetFood.dry,
    meals: json['meals'] as int,
    foodName: json['food_name'] as String?,
    dryKcal: json['dry_kcal'] as int?,
    wetKcal: json['wet_kcal'] as int?,
    wetGrams: json['wet_grams'] as int?,
    activity: PetActivity.values.where((it) => it.name == json['activity']).firstOrNull,
    adjustment: json['adjustment'] as int? ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'pet_id': petId,
    'food': food.name,
    'food_name': foodName,
    'dry_kcal': dryKcal,
    'wet_kcal': wetKcal,
    'wet_grams': wetGrams,
    'activity': activity?.name,
    'meals': meals,
    'adjustment': adjustment,
  };
}
