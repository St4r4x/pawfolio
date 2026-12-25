import '../date_only.dart';
import '../formatting.dart';
import '../weights.dart';

/// What someone looking after the pet has to know.
typedef PetCare = ({String? meals, String? habits, String? contact});

class Pet {
  const Pet({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.species,
    this.breed,
    this.birthDate,
    this.photoUrl,
    this.sex,
    this.neutered,
    this.microchip,
    this.allergies,
    this.targetWeight,
    this.care = (meals: null, habits: null, contact: null),
  });

  final String id;
  final String ownerId;
  final String name;
  final String species;
  final String? breed;
  final DateTime? birthDate;
  final String? photoUrl;

  /// 'male' or 'female'.
  final String? sex;
  final bool? neutered;

  /// Digits only.
  final String? microchip;
  final String? allergies;

  /// Changed on its own, with [PetsRepository.setTargetWeight].
  final WeightRange? targetWeight;

  /// Changed on its own too, with [PetsRepository.setCare].
  final PetCare care;

  factory Pet.fromJson(Map<String, dynamic> json) => Pet(
        id: json['id'] as String,
        ownerId: json['owner_id'] as String,
        name: json['name'] as String,
        species: json['species'] as String,
        breed: json['breed'] as String?,
        birthDate: json['birth_date'] == null ? null : DateTime.parse(json['birth_date'] as String),
        photoUrl: json['photo_url'] as String?,
        sex: json['sex'] as String?,
        neutered: json['neutered'] as bool?,
        microchip: json['microchip'] as String?,
        allergies: json['allergies'] as String?,
        targetWeight: switch ((json['target_weight_min'], json['target_weight_max'])) {
          (final num min, final num max) => (min: min.toDouble(), max: max.toDouble()),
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
        photoUrl: photoUrl,
        sex: sex,
        neutered: neutered,
        microchip: microchip,
        allergies: allergies,
        targetWeight: targetWeight,
        care: care,
      );

  // Always sent, even when null: toInsertJson is reused for update(), and an
  // omitted key leaves the existing column untouched instead of clearing it.
  // The target weight and the care are left out for that very reason: this form
  // doesn't hold them.
  Map<String, dynamic> toInsertJson({required String ownerId}) => {
        'owner_id': ownerId,
        'name': name,
        'species': species,
        'breed': breed,
        'birth_date': birthDate == null ? null : dateOnly(birthDate!),
        'photo_url': photoUrl,
        'sex': sex,
        'neutered': neutered,
        'microchip': microchip,
        'allergies': allergies,
      };
}

const _speciesLabels = {'dog': 'Chien', 'cat': 'Chat', 'other': 'Autre'};

String speciesLabel(String species) => _speciesLabels[species] ?? species;

/// "Berger Allemand · 5 ans"
String petDescription(Pet pet, {DateTime? now}) => [
  pet.breed ?? speciesLabel(pet.species),
  if (pet.birthDate case final birthDate?) ageLabel(birthDate, now: now),
].join(' · ');

/// "Mâle, stérilisé", or null when neither is known.
String? sexLabel(Pet pet) {
  final feminine = pet.sex == 'female' ? 'e' : '';
  final neutered = switch (pet.neutered) {
    true => 'stérilisé$feminine',
    false => 'non stérilisé$feminine',
    null => null,
  };
  return switch (pet.sex) {
    'male' => ['Mâle', ?neutered].join(', '),
    'female' => ['Femelle', ?neutered].join(', '),
    _ => neutered == null ? null : capitalized(neutered),
  };
}

/// "250 269 812 345 678": easier to read out than fifteen digits in a row.
String microchipLabel(String microchip) =>
    microchip.replaceAllMapped(RegExp(r'\d{3}(?=\d)'), (group) => '${group[0]} ');
