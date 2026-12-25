/// The usual vaccines of each species, by the names written in a health record.
const _usualVaccines = {
  'dog': ['CHPPiL', 'Rage', 'Leptospirose', 'Toux du chenil', 'Leishmaniose', 'Piroplasmose'],
  'cat': ['Typhus-coryza', 'Leucose', 'Rage', 'Chlamydiose'],
  'rabbit': ['Myxomatose', 'VHD'],
};

/// Names to offer for a new vaccination: first those a pet already had, spelled
/// the same way so that the new one settles the old one's reminder.
List<String> suggestedVaccines(String? species, Iterable<String> given) {
  final names = <String, String>{};
  for (final name in [...given, ...?_usualVaccines[species]]) {
    names.putIfAbsent(name.trim().toLowerCase(), () => name.trim());
  }
  return names.values.toList();
}
