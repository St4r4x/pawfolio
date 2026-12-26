import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../doses.dart';
import '../models/treatment.dart';
import '../repositories/treatments_repository.dart';
import 'current_user_id_provider.dart';
import 'offline_provider.dart';
import 'outbox_provider.dart';
import 'reminders_provider.dart';

final treatmentsRepositoryProvider = Provider(
  (ref) => TreatmentsRepository(
    Supabase.instance.client,
    load: ref.watch(offlineCopiesProvider).load,
    save: ref.watch(outboxProvider).save,
  ),
);

final treatmentsProvider = FutureProvider.family<List<Treatment>, String>((
  ref,
  petId,
) {
  // Watched only to invalidate this cache when the signed-in user changes;
  // the id itself isn't used (see current_user_id_provider.dart).
  ref.watch(currentUserIdProvider);
  return ref.watch(treatmentsRepositoryProvider).fetchForPet(petId);
});

/// Ticks a dose of [course], or takes that back, wherever it is shown. Returns who had
/// already ticked it, if anyone: this phone hadn't heard of it yet.
Future<DoseTick?> setGiven(
  ProviderContainer container,
  Treatment course,
  Dose dose, {
  required bool given,
}) async {
  final repository = container.read(treatmentsRepositoryProvider);
  DoseTick? before;
  if (given) {
    before = await repository.give(course.id, dose);
  } else {
    await repository.takeBack(course.id, dose);
  }
  container
    ..invalidate(treatmentsProvider(course.petId))
    ..invalidate(upcomingRemindersProvider);
  return before;
}
