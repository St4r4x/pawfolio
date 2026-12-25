import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../repositories/offline_copies.dart';
import 'current_user_id_provider.dart';
import 'documents_provider.dart';
import 'favorite_vets_provider.dart';
import 'household_provider.dart';
import 'journal_provider.dart';
import 'pets_provider.dart';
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

final offlineCopiesProvider = Provider((ref) {
  // Everything that is loaded depends on this provider, which can't refresh it
  // by itself: the container can.
  final container = ref.container;
  return OfflineCopies(
    userId: () => Supabase.instance.client.auth.currentUser?.id,
    onLoaded: (copiedAt) => container.read(copyDateProvider.notifier).report(copiedAt),
    onNewer: () => refreshEverything(container.invalidate),
  );
});

/// Copies the whole record of every pet while the server answers, not only the
/// pages that were opened, and forgets it all when the user signs out. Watched by
/// the app's root widget.
final offlineRecordsProvider = Provider<void>((ref) {
  ref
    ..listen(currentUserIdProvider, (previous, next) {
      if (next.hasValue && next.value == null) ref.read(offlineCopiesProvider).clear();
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
          documentsProvider(pet.id).future,
        ]) {
          // The page that needs them says so when they can't be loaded.
          ref.read(records).ignore();
        }
      }
      ref.read(favoriteVetsProvider.future).ignore();
    });
});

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
    documentsProvider,
    favoriteVetsProvider,
    householdProvider,
  ]) {
    invalidate(provider);
  }
}
