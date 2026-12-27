import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/care_routine.dart';
import '../repositories/care_routines_repository.dart';
import 'clock_provider.dart';
import 'current_user_id_provider.dart';
import 'offline_provider.dart';
import 'outbox_provider.dart';
import 'reminders_provider.dart';

final careRoutinesRepositoryProvider = Provider(
  (ref) => CareRoutinesRepository(
    Supabase.instance.client,
    load: ref.watch(offlineCopiesProvider).load,
    save: ref.watch(outboxProvider).save,
  ),
);

/// Those of every pet.
final allCareRoutinesProvider = FutureProvider<List<CareRoutine>>((ref) {
  // Watched only to invalidate this cache when the signed-in user changes;
  // the id itself isn't used (see current_user_id_provider.dart).
  ref.watch(currentUserIdProvider);
  return ref.watch(careRoutinesRepositoryProvider).fetchAll();
});

/// Those of one pet, the next to do first.
final careRoutinesProvider = FutureProvider.family<List<CareRoutine>, String>((ref, petId) async {
  final all = await ref.watch(allCareRoutinesProvider.future);
  return [
    for (final routine in all)
      if (routine.petId == petId) routine,
  ]..sort((a, b) => a.nextOn.compareTo(b.nextOn));
});

/// Notes that [routine] was done today, or takes that back when it isn't [done]: the time
/// before is then the last one again.
Future<void> setDone(ProviderContainer container, CareRoutine routine, {required bool done}) async {
  await container
      .read(careRoutinesRepositoryProvider)
      .setLastTime(
        routine.id,
        done
            ? (
                on: container.read(clockProvider)(),
                by: await readCurrentUserId(container),
              )
            : (on: routine.doneOn, by: routine.doneBy),
      );
  container
    ..invalidate(allCareRoutinesProvider)
    ..invalidate(upcomingRemindersProvider);
}
