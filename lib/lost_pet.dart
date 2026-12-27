import 'formatting.dart';
import 'models/pet.dart';

/// What goes on the poster of a pet that ran away. Strangers read it: the numbers of its
/// microchip and of its tattoo are not there on purpose, crooks use them to pass for the
/// national register.
class LostNotice {
  const LostNotice({
    required this.pet,
    required this.since,
    required this.phone,
    this.place,
    this.signs,
  });

  final Pet pet;
  final DateTime since;

  /// Empty as long as it isn't known.
  final String phone;
  final String? place;

  /// What tells it from another one: a collar, a spot, its temper.
  final String? signs;

  bool get _isFemale => pet.sex == 'female';

  String get headline => _isFemale ? 'PERDUE' : 'PERDU';

  /// "Berger Allemand, mâle, 5 ans"
  String description({DateTime? now}) => [
    pet.breed ?? speciesLabel(pet.species),
    if (pet.sex != null) _isFemale ? 'femelle' : 'mâle',
    if (pet.birthDate case final birthDate?)
      ageLabel(birthDate, now: now, approximate: pet.birthDateApproximate),
  ].join(', ');

  /// "Perdu le jeudi 24 décembre", and where on the next line.
  String get lastSeen => [
    '${_isFemale ? 'Perdue' : 'Perdu'} le ${weekdayDate(since)}',
    ?place,
  ].join('\n');

  /// How a vet can tell whose it is. Null when nobody could.
  String? get identification {
    final identified = 'Identifié${_isFemale ? 'e' : ''}';
    if (pet.microchip != null) return "$identified par une puce, qu'un vétérinaire peut lire";
    return pet.tattoo == null ? null : '$identified par un tatouage';
  }

  String get question => "Vous l'avez ${_isFemale ? 'vue' : 'vu'} ? Appelez le";
}

/// "Rex est perdu", "Mia est perdue"
String lostLabel(Pet pet) => '${pet.name} est ${pet.sex == 'female' ? 'perdue' : 'perdu'}';

/// The first French phone number written somewhere in [text], or null.
String? phoneIn(String? text) =>
    text == null ? null : RegExp(r'(?:\+33[\s.-]?|\b0)[1-9](?:[\s.-]?\d{2}){4}\b').firstMatch(text)?[0];
