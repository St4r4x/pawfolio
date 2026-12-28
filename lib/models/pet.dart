import '../body_shape.dart';
import '../date_only.dart';
import '../formatting.dart';
import '../weights.dart';

/// What someone looking after the pet has to know.
typedef PetCare = ({String? meals, String? habits, String? contact});

/// When it needs more care than others.
enum LifeStage { young, senior }

class Pet {
  const Pet({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.species,
    this.breed,
    this.birthDate,
    this.birthDateApproximate = false,
    this.diedOn,
    this.photoUrl,
    this.sex,
    this.neutered,
    this.microchip,
    this.tattoo,
    this.allergies,
    this.conditions,
    this.targetWeight,
    this.bodyCheck,
    this.weighing,
    this.care = (meals: null, habits: null, contact: null),
  });

  final String id;
  final String ownerId;
  final String name;

  /// One of the keys of [speciesLabels].
  final String species;
  final String? breed;
  final DateTime? birthDate;

  /// Whether [birthDate] was worked out from an age. It then says how old the pet is,
  /// roughly, but not when its birthday is.
  final bool birthDateApproximate;

  /// Null as long as it lives. Its page is then kept, without any reminder. Changed on
  /// its own, with [PetsRepository.setDiedOn].
  final DateTime? diedOn;
  final String? photoUrl;

  /// 'male' or 'female'.
  final String? sex;
  final bool? neutered;

  /// Digits only.
  final String? microchip;

  /// Capital letters and digits only, in its ear most often.
  final String? tattoo;
  final String? allergies;

  /// What it lives with, such as diabetes.
  final String? conditions;

  /// Changed on its own, with [PetsRepository.setTargetWeight].
  final WeightRange? targetWeight;

  /// Whether it is too thin or too round, and when that was last checked. Changed with
  /// [PetsRepository.setBodyCheck].
  final BodyCheck? bodyCheck;

  /// When to be reminded to weigh it. Changed with [PetsRepository.setWeighing].
  final WeighingPlan? weighing;

  /// Changed on its own too, with [PetsRepository.setCare].
  final PetCare care;

  bool get isInMemory => diedOn != null;

  /// Its weight then says something from one month to the next, not against a target.
  bool get isGrowing =>
      !isInMemory && const {'dog', 'cat', 'rabbit'}.contains(species) && isYoung(birthDate);

  /// Null in between, without an age, and for the species it says little about. A cat gets
  /// old later than most dogs, for which it depends on their size.
  LifeStage? lifeStage({DateTime? now}) {
    final birthDate = this.birthDate;
    final seniorAt = const {'dog': 8, 'cat': 10}[species];
    if (birthDate == null || seniorAt == null) return null;
    if (isYoung(birthDate, now: now)) return LifeStage.young;
    return ageInMonths(birthDate, now: now) >= seniorAt * 12 ? LifeStage.senior : null;
  }

  factory Pet.fromJson(Map<String, dynamic> json) => Pet(
        id: json['id'] as String,
        ownerId: json['owner_id'] as String,
        name: json['name'] as String,
        species: json['species'] as String,
        breed: json['breed'] as String?,
        birthDate: json['birth_date'] == null ? null : DateTime.parse(json['birth_date'] as String),
        birthDateApproximate: json['birth_date_approximate'] as bool? ?? false,
        diedOn: json['died_on'] == null ? null : DateTime.parse(json['died_on'] as String),
        photoUrl: json['photo_url'] as String?,
        sex: json['sex'] as String?,
        neutered: json['neutered'] as bool?,
        microchip: json['microchip'] as String?,
        tattoo: json['tattoo'] as String?,
        allergies: json['allergies'] as String?,
        conditions: json['conditions'] as String?,
        targetWeight: switch ((json['target_weight_min'], json['target_weight_max'])) {
          (final num min, final num max) => (min: min.toDouble(), max: max.toDouble()),
          _ => null,
        },
        bodyCheck: switch ((BodyShape.fromJson(json['body_shape']), json['body_shape_on'])) {
          (final shape?, final String on) => (shape: shape, on: DateTime.parse(on)),
          _ => null,
        },
        weighing: switch ((WeighingRhythm.fromJson(json['weigh_every']), json['weighing_from'])) {
          (final every?, final String from) => (every: every, from: DateTime.parse(from)),
          _ => null,
        },
        care: (
          meals: json['meals'] as String?,
          habits: json['habits'] as String?,
          contact: json['care_contact'] as String?,
        ),
      );

  Pet withCare(PetCare care) => Pet(
        id: id,
        ownerId: ownerId,
        name: name,
        species: species,
        breed: breed,
        birthDate: birthDate,
        birthDateApproximate: birthDateApproximate,
        diedOn: diedOn,
        photoUrl: photoUrl,
        sex: sex,
        neutered: neutered,
        microchip: microchip,
        tattoo: tattoo,
        allergies: allergies,
        conditions: conditions,
        targetWeight: targetWeight,
        bodyCheck: bodyCheck,
        weighing: weighing,
        care: care,
      );

  // Always sent, even when null: toInsertJson is reused for update(), and an
  // omitted key leaves the existing column untouched instead of clearing it.
  // Whatever has its own setter in PetsRepository is left out for that very reason:
  // this form doesn't hold it.
  Map<String, dynamic> toInsertJson({required String ownerId}) => {
        'owner_id': ownerId,
        'name': name,
        'species': species,
        'breed': breed,
        'birth_date': birthDate == null ? null : dateOnly(birthDate!),
        'birth_date_approximate': birthDate != null && birthDateApproximate,
        'photo_url': photoUrl,
        'sex': sex,
        'neutered': neutered,
        'microchip': microchip,
        'tattoo': tattoo,
        'allergies': allergies,
        'conditions': conditions,
      };
}

/// Every species the database accepts, in the order they are offered.
const speciesLabels = {
  'dog': 'Chien',
  'cat': 'Chat',
  'rabbit': 'Lapin',
  'rodent': 'Rongeur',
  'bird': 'Oiseau',
  'other': 'Autre',
};

/// The species of the pets there are still to look after, for tips.
Set<String> livingSpecies(Iterable<Pet> pets) => {
  for (final pet in pets)
    if (!pet.isInMemory) pet.species,
};

/// A newer version of the app may know others.
String speciesLabel(String species) => speciesLabels[species] ?? speciesLabels['other']!;

/// "Berger Allemand", then "5 ans", or how old it was when it died.
List<String> breedAndAge(Pet pet, {DateTime? now}) => [
  pet.breed ?? speciesLabel(pet.species),
  if (pet.birthDate case final birthDate?)
    ageLabel(birthDate, now: pet.diedOn ?? now, approximate: pet.birthDateApproximate),
];

/// The same on one line: "Berger Allemand · 5 ans".
String petDescription(Pet pet, {DateTime? now}) => breedAndAge(pet, now: now).join(' · ');

/// "2014 – 2026", or the last year alone. Only for a pet that died.
String yearsLabel(Pet pet) =>
    [if (pet.birthDate case final birthDate?) birthDate.year, pet.diedOn!.year].join(' – ');

/// "Née le 12 mars 2014", or "Née vers 2014" when only the age is known.
String? birthLabel(Pet pet) => switch (pet.birthDate) {
  null => null,
  final date => [
    _bySex(pet, male: 'Né', female: 'Née', unknown: 'Naissance'),
    pet.birthDateApproximate ? 'vers ${date.year}' : 'le ${fullDate(date)}',
  ].join(' '),
};

/// "Décédée le 3 décembre 2026", or null.
String? deathLabel(Pet pet) => switch (pet.diedOn) {
  null => null,
  final date =>
    '${_bySex(pet, male: 'Décédé', female: 'Décédée', unknown: 'Décès')} le ${fullDate(date)}',
};

String _bySex(Pet pet, {required String male, required String female, required String unknown}) =>
    switch (pet.sex) {
      'male' => male,
      'female' => female,
      _ => unknown,
    };

/// "stérilisée", "non stérilisé", or null when it isn't known.
String? neuteredLabel(Pet pet) {
  final feminine = pet.sex == 'female' ? 'e' : '';
  return switch (pet.neutered) {
    true => 'stérilisé$feminine',
    false => 'non stérilisé$feminine',
    null => null,
  };
}

/// "Mâle, stérilisé", or null when neither is known.
String? sexLabel(Pet pet) {
  final neutered = neuteredLabel(pet);
  return switch (pet.sex) {
    'male' => ['Mâle', ?neutered].join(', '),
    'female' => ['Femelle', ?neutered].join(', '),
    _ => neutered == null ? null : capitalized(neutered),
  };
}

/// "250 269 812 345 678": easier to read out than fifteen digits in a row.
String microchipLabel(String microchip) =>
    microchip.replaceAllMapped(RegExp(r'\d{3}(?=\d)'), (group) => '${group[0]} ');

/// "Puce 250 269 812 345 678 · Tatouage 2ABC123", or null without either.
String? identificationLabel(Pet pet) {
  final Pet(:microchip, :tattoo) = pet;
  final parts = [
    if (microchip != null) 'Puce ${microchipLabel(microchip)}',
    if (tattoo != null) 'Tatouage $tattoo',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}
