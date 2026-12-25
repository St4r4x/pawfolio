import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/favorite_vet.dart';
import '../repositories/favorite_vets_repository.dart';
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
