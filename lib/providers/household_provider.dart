import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../repositories/household_repository.dart';
import 'current_user_id_provider.dart';
import 'favorite_vets_provider.dart';
import 'pets_provider.dart';

final householdRepositoryProvider = Provider(
  (ref) => HouseholdRepository(Supabase.instance.client),
);

/// Everyone who shares their pets with the user, the user included. With nobody
/// else in it, nothing is shared.
final householdProvider = FutureProvider<List<HouseholdPerson>>((ref) {
  // Watched only to invalidate this cache when the signed-in user changes;
  // the id itself isn't used (see current_user_id_provider.dart).
  ref.watch(currentUserIdProvider);
  return ref.watch(householdRepositoryProvider).fetchPeople();
});

/// To call after joining or leaving: other pets and vets come and go. Their
/// reminders follow the pets.
void refreshHousehold(ProviderContainer container) {
  container.invalidate(householdProvider);
  container.invalidate(petsProvider);
  container.invalidate(favoriteVetsProvider);
}
