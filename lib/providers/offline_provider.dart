import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../repositories/offline_copies.dart';
import 'care_routines_provider.dart';
import 'current_user_id_provider.dart';
import 'documents_provider.dart';
import 'expenses_provider.dart';
import 'favorite_vets_provider.dart';
import 'food_bags_provider.dart';
import 'household_provider.dart';
import 'heats_provider.dart';
import 'journal_provider.dart';
import 'moments_provider.dart';
import 'outbox_provider.dart';
import 'pets_provider.dart';
import 'rations_provider.dart';
import 'sittings_provider.dart';
import 'treatments_provider.dart';
import 'vaccinations_provider.dart';
import 'vet_visits_provider.dart';
import 'weight_entries_provider.dart';

/// When the server can't be reached, the date of the copy on screen.
class CopyDateNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void report(DateTime? copiedAt) => state = copiedAt;
}

final copyDateProvider = NotifierProvider<CopyDateNotifier, DateTime?>(CopyDateNotifier.new);

final Provider<OfflineCopies> offlineCopiesProvider = Provider((ref) {
  // Everything that is loaded depends on this provider, which can't refresh it
  // by itself: the container can.
  final container = ref.container;
  return OfflineCopies(
    userId: () => Supabase.instance.client.auth.currentUser?.id,
    onLoaded: (copiedAt) {
      container.read(copyDateProvider.notifier).report(copiedAt);
      if (copiedAt == null) container.read(outboxProvider).sendAll().ignore();
    },
    onNewer: () => refreshEverything(container.invalidate),
    waiting: () => container.read(outboxProvider).waiting(),
  );
});

/// Copies the whole record of every pet while the server answers, not only the
/// pages that were opened, and forgets it all when the user signs out. Watched by
/// the app's root widget.
final offlineRecordsProvider = Provider<void>((ref) {
  ref
    ..listen(currentUserIdProvider, (previous, next) {
      if (!next.hasValue || next.value != null) return;
      ref.read(offlineCopiesProvider).clear();
      ref.read(documentsRepositoryProvider).forgetAll();
    })
    ..listen(petsProvider, (previous, next) {
      if (next.isLoading || !next.hasValue || ref.read(copyDateProvider) != null) return;
      for (final pet in next.requireValue) {
        for (final records in [
          vaccinationsProvider(pet.id).future,
          treatmentsProvider(pet.id).future,
          vetVisitsProvider(pet.id).future,
          weightEntriesProvider(pet.id).future,
          journalProvider(pet.id).future,
          expensesProvider(pet.id).future,
          heatsProvider(pet.id).future,
          rationProvider(pet.id).future,
        ]) {
          // The page that needs them says so when they can't be loaded.
          ref.read(records).ignore();
        }
      }
      _keepDocuments(ref, [for (final pet in next.requireValue) pet.id]).ignore();
      ref.read(favoriteVetsProvider.future).ignore();
      ref.read(allCareRoutinesProvider.future).ignore();
      ref.read(foodBagsProvider.future).ignore();
      ref.read(momentsProvider.future).ignore();
    });
});

/// Keeps the files of every pet as well: a prescription is of use at the vet's.
Future<void> _keepDocuments(Ref ref, List<String> petIds) async {
  final documents = await Future.wait([
    for (final petId in petIds) ref.read(documentsProvider(petId).future),
  ]);
  // Not from a copy, which may not know about the last ones.
  if (!ref.mounted || ref.read(copyDateProvider) != null) return;
  await ref.read(documentsRepositoryProvider).keepAll(documents.expand((of) => of));
}

/// Loads again whatever is on screen, which stays there until the answer comes.
void refreshEverything(void Function(ProviderOrFamily provider) invalidate) {
  for (final provider in <ProviderOrFamily>[
    // Reminders follow the pets.
    petsProvider,
    vaccinationsProvider,
    treatmentsProvider,
    vetVisitsProvider,
    weightEntriesProvider,
    journalProvider,
    expensesProvider,
    heatsProvider,
    rationProvider,
    allCareRoutinesProvider,
    foodBagsProvider,
    momentsProvider,
    documentsProvider,
    favoriteVetsProvider,
    householdProvider,
    sittingsProvider,
    // For those who aren't signed in.
    sitterSheetProvider,
  ]) {
    invalidate(provider);
  }
}
