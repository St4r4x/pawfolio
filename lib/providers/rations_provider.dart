import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ration.dart';
import '../repositories/rations_repository.dart';
import 'current_user_id_provider.dart';
import 'offline_provider.dart';
import 'outbox_provider.dart';

final rationsRepositoryProvider = Provider(
  (ref) => RationsRepository(
    Supabase.instance.client,
    load: ref.watch(offlineCopiesProvider).load,
    save: ref.watch(outboxProvider).save,
  ),
);

final rationProvider = FutureProvider.family<Ration?, String>((ref, petId) {
  // Watched only to invalidate this cache when the signed-in user changes;
  // the id itself isn't used (see current_user_id_provider.dart).
  ref.watch(currentUserIdProvider);
  return ref.watch(rationsRepositoryProvider).fetchForPet(petId);
});
