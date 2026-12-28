import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sitter_sheet.dart';
import '../models/sitting.dart';
import '../repositories/sitter_repository.dart';
import '../repositories/sittings_repository.dart';
import 'clock_provider.dart';
import 'current_user_id_provider.dart';
import 'offline_provider.dart';

final sittingsRepositoryProvider = Provider(
  (ref) => SittingsRepository(
    Supabase.instance.client,
    load: ref.watch(offlineCopiesProvider).load,
  ),
);

/// Who looks after which pets of the household, now or later.
final sittingsProvider = FutureProvider<List<Sitting>>((ref) {
  // Watched only to invalidate this cache when the signed-in user changes;
  // the id itself isn't used (see current_user_id_provider.dart).
  ref.watch(currentUserIdProvider);
  return ref.watch(sittingsRepositoryProvider).fetchCurrent(now: ref.read(clockProvider)());
});

final sitterRepositoryProvider = Provider((ref) => SitterRepository(Supabase.instance.client));

/// What a sitter's link opens, by its secret. Null when it doesn't work.
final sitterSheetProvider = FutureProvider.family<SitterSheet?, String>(
  (ref, secret) => ref.watch(sitterRepositoryProvider).fetch(secret),
);
