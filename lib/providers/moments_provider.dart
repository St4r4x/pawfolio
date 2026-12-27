import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/moment.dart';
import '../repositories/moments_repository.dart';
import 'clock_provider.dart';
import 'current_user_id_provider.dart';
import 'offline_provider.dart';
import 'outbox_provider.dart';

final momentsRepositoryProvider = Provider(
  (ref) => MomentsRepository(
    Supabase.instance.client,
    load: ref.watch(offlineCopiesProvider).load,
    save: ref.watch(outboxProvider).save,
  ),
);

/// The meals and walks of every pet these last days, the latest first.
final momentsProvider = FutureProvider<List<Moment>>((ref) {
  // Watched only to invalidate this cache when the signed-in user changes;
  // the id itself isn't used (see current_user_id_provider.dart).
  ref.watch(currentUserIdProvider);
  return ref.watch(momentsRepositoryProvider).fetchLatest(now: ref.read(clockProvider)());
});
