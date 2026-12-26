import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../formatting.dart';
import '../models/pet.dart';
import '../models/vet_visit.dart';
import 'clock_provider.dart';
import 'documents_provider.dart';
import 'pets_provider.dart';
import 'vet_visits_provider.dart';

const _prefsKey = 'settled_visits';

/// The visits there is nothing left to say about, as far as this phone knows.
class SettledVisitsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async =>
      (await SharedPreferences.getInstance()).getStringList(_prefsKey)?.toSet() ?? const {};

  Future<void> add(String id) async {
    final ids = [...(await future).where((other) => other != id), id];
    // The older ones are too far away to come back.
    final kept = ids.skip(ids.length > 20 ? ids.length - 20 : 0);
    state = AsyncData(kept.toSet());
    await (await SharedPreferences.getInstance()).setStringList(_prefsKey, kept.toList());
  }
}

final settledVisitsProvider = AsyncNotifierProvider<SettledVisitsNotifier, Set<String>>(
  SettledVisitsNotifier.new,
);

/// The latest visit to come back to while it is fresh in mind: over for less than a week,
/// with no price and no document.
final visitToCompleteProvider = Provider<({Pet pet, VetVisit visit})?>((ref) {
  final settled = ref.watch(settledVisitsProvider).value;
  if (settled == null) return null;
  final now = ref.watch(clockProvider)();
  ({Pet pet, VetVisit visit})? latest;
  for (final pet in ref.watch(petsProvider).value ?? const <Pet>[]) {
    if (pet.isInMemory) continue;
    final visits = ref.watch(vetVisitsProvider(pet.id)).value;
    final documents = ref.watch(documentsProvider(pet.id)).value;
    if (visits == null || documents == null) continue;
    for (final visit in visits) {
      if (visit.price == null &&
          visit.isOver(now: now) &&
          daysUntil(visit.visitDate, now: now) > -7 &&
          !settled.contains(visit.id) &&
          !documents.any((document) => document.record?.id == visit.id) &&
          (latest == null || visit.visitDate.isAfter(latest.visit.visitDate))) {
        latest = (pet: pet, visit: visit);
      }
    }
  }
  return latest;
});
