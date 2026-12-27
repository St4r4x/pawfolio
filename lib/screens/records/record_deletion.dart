import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../error_message.dart';
import '../../models/care_routine.dart';
import '../../models/expense.dart';
import '../../models/heat.dart';
import '../../models/journal_entry.dart';
import '../../models/moment.dart';
import '../../models/treatment.dart';
import '../../models/vaccination.dart';
import '../../models/vet_visit.dart';
import '../../models/weight_entry.dart';
import '../../providers/care_routines_provider.dart';
import '../../providers/expenses_provider.dart';
import '../../providers/heats_provider.dart';
import '../../providers/journal_provider.dart';
import '../../providers/moments_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/treatments_provider.dart';
import '../../providers/vaccinations_provider.dart';
import '../../providers/vet_visits_provider.dart';
import '../../providers/weight_entries_provider.dart';
import '../../widgets/delete_record_button.dart';

/// How to delete [record], of any kind a pet has several of.
Deletion recordDeletion(Object record) => switch (record) {
  final Vaccination it => Deletion(
    label: 'Supprimer ce vaccin',
    done: 'Vaccin supprimé',
    delete: (container) => container.read(vaccinationsRepositoryProvider).delete(it.id),
    restore: (container) => container.read(vaccinationsRepositoryProvider).create(it),
    refreshes: [vaccinationsProvider(it.petId), upcomingRemindersProvider],
  ),
  final Treatment it => Deletion(
    label: 'Supprimer ce traitement',
    done: 'Traitement supprimé',
    delete: (container) => container.read(treatmentsRepositoryProvider).delete(it.id),
    restore: (container) => container.read(treatmentsRepositoryProvider).create(it),
    refreshes: [treatmentsProvider(it.petId), upcomingRemindersProvider],
  ),
  final VetVisit it => Deletion(
    label: 'Supprimer ce rendez-vous',
    done: 'Rendez-vous supprimé',
    delete: (container) => container.read(vetVisitsRepositoryProvider).delete(it.id),
    restore: (container) => container.read(vetVisitsRepositoryProvider).create(it),
    refreshes: [vetVisitsProvider(it.petId), upcomingRemindersProvider],
  ),
  final WeightEntry it => Deletion(
    label: 'Supprimer cette pesée',
    done: 'Pesée supprimée',
    delete: (container) => container.read(weightEntriesRepositoryProvider).delete(it.id),
    restore: (container) => container.read(weightEntriesRepositoryProvider).create(it),
    refreshes: [weightEntriesProvider(it.petId), upcomingRemindersProvider],
  ),
  final Expense it => Deletion(
    label: 'Supprimer cette dépense',
    done: 'Dépense supprimée',
    delete: (container) => container.read(expensesRepositoryProvider).delete(it.id),
    restore: (container) => container.read(expensesRepositoryProvider).create(it),
    refreshes: [expensesProvider(it.petId)],
  ),
  final JournalEntry it => Deletion(
    label: 'Supprimer du journal',
    done: 'Supprimé du journal',
    delete: (container) => container.read(journalRepositoryProvider).delete(it.id),
    restore: (container) => container.read(journalRepositoryProvider).create(it),
    refreshes: [journalProvider(it.petId)],
  ),
  final Heat it => Deletion(
    label: 'Supprimer ces chaleurs',
    done: 'Chaleurs supprimées',
    delete: (container) => container.read(heatsRepositoryProvider).delete(it.id),
    restore: (container) => container.read(heatsRepositoryProvider).create(it),
    refreshes: [heatsProvider(it.petId)],
  ),
  final CareRoutine it => Deletion(
    label: 'Supprimer ce soin',
    done: 'Soin supprimé',
    delete: (container) => container.read(careRoutinesRepositoryProvider).delete(it.id),
    restore: (container) => container.read(careRoutinesRepositoryProvider).create(it),
    refreshes: [allCareRoutinesProvider, upcomingRemindersProvider],
  ),
  final Moment it => Deletion(
    label: switch (it.kind) {
      MomentKind.meal => 'Supprimer ce repas',
      MomentKind.walk => 'Supprimer cette sortie',
    },
    done: switch (it.kind) {
      MomentKind.meal => 'Repas supprimé',
      MomentKind.walk => 'Sortie supprimée',
    },
    delete: (container) => container.read(momentsRepositoryProvider).delete(it.id),
    restore: (container) => container.read(momentsRepositoryProvider).create(it),
    refreshes: [momentsProvider],
  ),
  _ => throw ArgumentError.value(record, 'record', 'Not a record'),
};

/// Deletes [record] from its line in a list. Returns whether it is gone: otherwise, the
/// user was told why.
Future<bool> deleteRecord(BuildContext context, Object record) async {
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    await recordDeletion(record).run(messenger, container);
    return true;
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    return false;
  }
}
