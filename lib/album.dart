import 'dart:math';

import 'formatting.dart';
import 'models/pet.dart';
import 'models/pet_document.dart';

/// Which [documents] are papers: those of the Documents page.
List<PetDocument> papersIn(Iterable<PetDocument> documents) => [
  for (final document in documents)
    if (document.takenOn == null) document,
];

/// Which [documents] are the photos of a pet's album, the latest first.
List<PetDocument> albumIn(Iterable<PetDocument> documents) => [
  for (final document in documents)
    if (document.takenOn != null) document,
]..sort((a, b) => switch (b.takenOn!.compareTo(a.takenOn!)) {
  // Of the same day: the last one added first.
  0 => b.createdAt.compareTo(a.createdAt),
  final order => order,
});

/// How old [pet] was on [day]: "3 mois". Null when nobody knows, and before it was born.
String? ageOn(DateTime day, Pet pet) => switch (pet.birthDate) {
  final birthDate? when !day.isBefore(birthDate) && !_isAfterDeath(day, pet) => ageLabel(
    birthDate,
    now: day,
    approximate: pet.birthDateApproximate,
  ),
  _ => null,
};

/// A photo of its grave, or one that was dated by the day it was added.
bool _isAfterDeath(DateTime day, Pet pet) => pet.diedOn != null && day.isAfter(pet.diedOn!);

/// The first and the last photo of an [album], the latest first, once there is enough time in
/// between for them to say something.
({PetDocument then, PetDocument now})? thenAndNow(List<PetDocument> album) =>
    album.length < 2 || daysUntil(album.first.takenOn!, now: album.last.takenOn) < 30
    ? null
    : (then: album.last, now: album.first);

/// At most [count] of the [photos] of an album, spread over the time they cover, in the same
/// order: one after the other, the one with the closest neighbours goes. Two at least.
List<PetDocument> spreadOver(List<PetDocument> photos, int count) {
  final kept = [...photos];
  while (kept.length > max(2, count)) {
    int timeAround(int index) =>
        kept[index - 1].takenOn!.difference(kept[index + 1].takenOn!).inDays;
    var closest = 1;
    for (var i = 2; i < kept.length - 1; i++) {
      if (timeAround(i) < timeAround(closest)) closest = i;
    }
    kept.removeAt(closest);
  }
  return kept;
}
