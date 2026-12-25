import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error_message.dart';
import '../models/journal_entry.dart';
import '../models/pet_document.dart';
import '../models/treatment.dart';
import '../models/vaccination.dart';
import '../models/vet_visit.dart';
import '../models/weight_entry.dart';
import '../reminders.dart';
import 'documents_provider.dart';
import 'journal_provider.dart';
import 'reminders_provider.dart';
import 'treatments_provider.dart';
import 'vaccinations_provider.dart';
import 'vet_visits_provider.dart';
import 'weight_entries_provider.dart';

/// Everything a pet's page shows, each list with the most recent first, and
/// reminders with the most pressing first.
typedef PetRecords = ({
  List<Vaccination> vaccinations,
  List<Treatment> treatments,
  List<VetVisit> vetVisits,
  List<WeightEntry> weights,
  List<JournalEntry> journal,
  List<PetDocument> documents,
  List<DueItem> reminders,
});

final petRecordsProvider = FutureProvider.family<PetRecords, String>((ref, petId) async {
  final vaccinations = ref.watch(vaccinationsProvider(petId).future);
  final treatments = ref.watch(treatmentsProvider(petId).future);
  final vetVisits = ref.watch(vetVisitsProvider(petId).future);
  final weights = ref.watch(weightEntriesProvider(petId).future);
  final journal = _journal(ref, petId);
  final documents = ref.watch(documentsProvider(petId).future);
  final reminders = ref.watch(upcomingRemindersProvider.future);
  // Together first, so that a failure is reported once, as it is.
  await Future.wait<void>([
    vaccinations,
    treatments,
    vetVisits,
    weights,
    journal,
    documents,
    reminders,
  ]);
  return (
    vaccinations: await vaccinations,
    treatments: await treatments,
    vetVisits: await vetVisits,
    weights: await weights,
    journal: await journal,
    documents: await documents,
    reminders: [
      for (final item in await reminders)
        if (item.petId == petId) item,
    ],
  );
});

/// Nothing without an answer nor a copy: the app was just updated, and never had the time
/// to keep one. The rest of the page did, and is worth showing.
Future<List<JournalEntry>> _journal(Ref ref, String petId) async {
  try {
    return await ref.watch(journalProvider(petId).future);
  } catch (error) {
    if (!isUnreachable(error)) rethrow;
    return const [];
  }
}

/// Loads a pet's records again, after an error or a pull to refresh.
void refreshPetRecords(WidgetRef ref, String petId) {
  ref.invalidate(vaccinationsProvider(petId));
  ref.invalidate(treatmentsProvider(petId));
  ref.invalidate(vetVisitsProvider(petId));
  ref.invalidate(weightEntriesProvider(petId));
  ref.invalidate(journalProvider(petId));
  ref.invalidate(documentsProvider(petId));
  ref.invalidate(upcomingRemindersProvider);
}
