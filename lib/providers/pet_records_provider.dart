import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/treatment.dart';
import '../models/vaccination.dart';
import '../models/vet_visit.dart';
import '../models/weight_entry.dart';
import '../reminders.dart';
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
  List<DueItem> reminders,
});

final petRecordsProvider = FutureProvider.family<PetRecords, String>((ref, petId) async {
  final vaccinations = ref.watch(vaccinationsProvider(petId).future);
  final treatments = ref.watch(treatmentsProvider(petId).future);
  final vetVisits = ref.watch(vetVisitsProvider(petId).future);
  final weights = ref.watch(weightEntriesProvider(petId).future);
  final reminders = ref.watch(upcomingRemindersProvider.future);
  // Together first, so that a failure is reported once, as it is.
  await Future.wait<void>([vaccinations, treatments, vetVisits, weights, reminders]);
  return (
    vaccinations: await vaccinations,
    treatments: await treatments,
    vetVisits: await vetVisits,
    weights: await weights,
    reminders: [
      for (final item in await reminders)
        if (item.petId == petId) item,
    ],
  );
});

/// Loads a pet's records again, after an error or a pull to refresh.
void refreshPetRecords(WidgetRef ref, String petId) {
  ref.invalidate(vaccinationsProvider(petId));
  ref.invalidate(treatmentsProvider(petId));
  ref.invalidate(vetVisitsProvider(petId));
  ref.invalidate(weightEntriesProvider(petId));
  ref.invalidate(upcomingRemindersProvider);
}
