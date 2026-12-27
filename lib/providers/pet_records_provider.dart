import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error_message.dart';
import '../models/care_routine.dart';
import '../models/expense.dart';
import '../models/heat.dart';
import '../models/journal_entry.dart';
import '../models/pet_document.dart';
import '../models/ration.dart';
import '../models/treatment.dart';
import '../models/vaccination.dart';
import '../models/vet_visit.dart';
import '../models/weight_entry.dart';
import '../reminders.dart';
import 'care_routines_provider.dart';
import 'documents_provider.dart';
import 'expenses_provider.dart';
import 'heats_provider.dart';
import 'journal_provider.dart';
import 'moments_provider.dart';
import 'rations_provider.dart';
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
  List<Expense> expenses,
  List<Heat> heats,
  Ration? ration,

  /// The next to do first.
  List<CareRoutine> routines,
  List<PetDocument> documents,
  List<DueItem> reminders,
});

final petRecordsProvider = FutureProvider.family<PetRecords, String>((ref, petId) async {
  final vaccinations = ref.watch(vaccinationsProvider(petId).future);
  final treatments = ref.watch(treatmentsProvider(petId).future);
  final vetVisits = ref.watch(vetVisitsProvider(petId).future);
  final weights = ref.watch(weightEntriesProvider(petId).future);
  final journal = _unlessUnreachable(ref.watch(journalProvider(petId).future), const <JournalEntry>[]);
  final expenses = _unlessUnreachable(ref.watch(expensesProvider(petId).future), const <Expense>[]);
  final heats = _unlessUnreachable(ref.watch(heatsProvider(petId).future), const <Heat>[]);
  final ration = _unlessUnreachable(ref.watch(rationProvider(petId).future), null);
  final routines = _unlessUnreachable(
    ref.watch(careRoutinesProvider(petId).future),
    const <CareRoutine>[],
  );
  final documents = ref.watch(documentsProvider(petId).future);
  final reminders = ref.watch(upcomingRemindersProvider.future);
  // Together first, so that a failure is reported once, as it is.
  await Future.wait<void>([
    vaccinations,
    treatments,
    vetVisits,
    weights,
    journal,
    expenses,
    heats,
    ration,
    routines,
    documents,
    reminders,
  ]);
  return (
    vaccinations: await vaccinations,
    treatments: await treatments,
    vetVisits: await vetVisits,
    weights: await weights,
    journal: await journal,
    expenses: await expenses,
    heats: await heats,
    ration: await ration,
    routines: await routines,
    documents: await documents,
    reminders: [
      for (final item in await reminders)
        if (item.petId == petId) item,
    ],
  );
});

/// [nothing] without an answer nor a copy: the app was just updated, and never had the time
/// to keep one. The rest of the page did, and is worth showing.
Future<T> _unlessUnreachable<T>(Future<T> records, T nothing) async {
  try {
    return await records;
  } catch (error) {
    if (!isUnreachable(error)) rethrow;
    return nothing;
  }
}

/// What [petRecordsProvider] has to say, for something that only needs it once.
Future<PetRecords> readPetRecords(ProviderContainer container, String petId) async {
  // Nobody may be watching it, and it only goes on loading for someone.
  final records = container.listen(petRecordsProvider(petId).future, (_, _) {});
  try {
    return await records.read();
  } finally {
    records.close();
  }
}

/// Loads a pet's records again, after an error or a pull to refresh.
void refreshPetRecords(WidgetRef ref, String petId) {
  ref.invalidate(vaccinationsProvider(petId));
  ref.invalidate(treatmentsProvider(petId));
  ref.invalidate(vetVisitsProvider(petId));
  ref.invalidate(weightEntriesProvider(petId));
  ref.invalidate(journalProvider(petId));
  ref.invalidate(expensesProvider(petId));
  ref.invalidate(heatsProvider(petId));
  ref.invalidate(rationProvider(petId));
  ref.invalidate(allCareRoutinesProvider);
  ref.invalidate(momentsProvider);
  ref.invalidate(documentsProvider(petId));
  ref.invalidate(upcomingRemindersProvider);
}
