import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../formatting.dart';
import '../models/favorite_vet.dart';
import '../repositories/favorite_vets_repository.dart';
import '../vets/vet_clinic.dart';
import 'current_user_id_provider.dart';
import 'offline_provider.dart';

final favoriteVetsRepositoryProvider = Provider(
  (ref) => FavoriteVetsRepository(
    Supabase.instance.client,
    load: ref.watch(offlineCopiesProvider).load,
  ),
);

final favoriteVetsProvider = FutureProvider<List<FavoriteVet>>((ref) {
  // Watched only to invalidate this cache when the signed-in user changes;
  // the id itself isn't used (see current_user_id_provider.dart).
  ref.watch(currentUserIdProvider);
  return ref.watch(favoriteVetsRepositoryProvider).fetchAll();
});

/// Keeps the opening hours of the favorites among [found], and the site of those that have
/// none, to know them without a search nor a connection. They come for free with one: nobody has to think of it, nor to hear that it
/// failed.
Future<void> keepFavoriteDetails(ProviderContainer container, List<VetClinic> found) async {
  try {
    final favorites = {
      for (final vet in await container.read(favoriteVetsProvider.future)) vet.clinic.id: vet,
    };
    var kept = false;
    for (final clinic in found) {
      final favorite = favorites[clinic.id];
      if (favorite == null) continue;
      if (favorite.clinic.website == null && clinic.website != null) {
        await container.read(favoriteVetsRepositoryProvider).noteWebsite(clinic);
        kept = true;
      }
      if (!clinic.saysWhen) continue;
      final isKnown =
          favorite.clinic.hours == clinic.hours &&
          favorite.clinic.takesEmergencies == clinic.takesEmergencies;
      if (isKnown && favorite.hoursSeenOn != null && daysUntil(favorite.hoursSeenOn!) >= 0) continue;
      await container.read(favoriteVetsRepositoryProvider).noteHours(clinic);
      kept = true;
    }
    if (kept) container.invalidate(favoriteVetsProvider);
  } catch (error) {
    debugPrint('Could not keep what was found about the favorites: $error');
  }
}
