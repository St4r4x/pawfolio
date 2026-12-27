import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../food_bags.dart';
import '../../insights.dart';
import '../../models/care_routine.dart';
import '../../models/expense.dart';
import '../../models/heat.dart';
import '../../models/journal_entry.dart';
import '../../models/moment.dart';
import '../../models/treatment.dart';
import '../../models/vaccination.dart';
import '../../models/vet_visit.dart';
import '../../models/weight_entry.dart';
import '../../providers/clock_provider.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/household_provider.dart';
import '../../providers/pet_records_provider.dart';
import '../../providers/pets_provider.dart';
import '../../weights.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/peek.dart';
import '../../widgets/quick_action.dart';
import '../../widgets/swipe_actions.dart';
import '../ration/bag_form.dart';
import 'care_routine_form.dart';
import 'expense_form.dart';
import 'heat_form.dart';
import 'journal_form.dart';
import 'moment_form.dart';
import 'record_deletion.dart';
import 'treatment_form.dart';
import 'vaccination_form.dart';
import 'vet_visit_form.dart';
import 'weight_form.dart';

/// What the lists of records have to know about [record], of any kind a pet has several of.
({String id, String petId, String name}) _about(Object record) => switch (record) {
  Vaccination(:final id, :final petId, :final name) => (id: id, petId: petId, name: name),
  Treatment(:final id, :final petId, :final name) => (id: id, petId: petId, name: name),
  VetVisit(:final id, :final petId, :final reason) => (id: id, petId: petId, name: reason),
  WeightEntry(:final id, :final petId) => (id: id, petId: petId, name: 'Pesée'),
  Expense(:final id, :final petId, :final kind, :final label) => (
    id: id,
    petId: petId,
    name: label ?? kind.label,
  ),
  JournalEntry(:final id, :final petId, :final symptom) => (
    id: id,
    petId: petId,
    name: symptom.label,
  ),
  Heat(:final id, :final petId) => (id: id, petId: petId, name: 'Chaleurs'),
  CareRoutine(:final id, :final petId, :final label) => (id: id, petId: petId, name: label),
  Moment(:final id, :final petId, :final kind) => (id: id, petId: petId, name: kind.label),
  _ => throw ArgumentError.value(record, 'record', 'Not a record'),
};

/// The form to change [record].
Widget recordForm(Object record) => switch (record) {
  final Vaccination it => VaccinationForm(petId: it.petId, existing: it),
  final Treatment it => TreatmentForm(petId: it.petId, existing: it),
  final VetVisit it => VetVisitForm(petId: it.petId, existing: it),
  final WeightEntry it => WeightForm(petId: it.petId, existing: it),
  final Expense it => ExpenseForm(petId: it.petId, existing: it),
  final JournalEntry it => JournalForm(petId: it.petId, existing: it),
  final Heat it => HeatForm(petId: it.petId, existing: it),
  final CareRoutine it => CareRoutineForm(petId: it.petId, existing: it),
  final Moment it => MomentForm(it),
  final FoodSupply it => BagForm(petId: it.bag.petId, existing: it),
  _ => throw ArgumentError.value(record, 'record', 'Not a record'),
};

Future<void> editRecord(BuildContext context, Object record) =>
    showFormSheet(context, recordForm(record));

/// The names of the user's favorite vets, by id, as far as they are known.
Map<String, String> vetNames(ProviderContainer container) => {
  for (final vet in container.read(favoriteVetsProvider).value ?? const [])
    vet.id: vet.clinic.name,
};

/// What the pet [petId] is weighed in.
WeightUnit unitOf(ProviderContainer container, String petId) => WeightUnit.of(
  container.read(petsProvider).value?.where((pet) => pet.id == petId).firstOrNull?.species,
);

/// The line of a [record]: slid to the left it is deleted, and held down it says more.
class RecordGestures extends StatelessWidget {
  RecordGestures(this.record, {required this.child, this.repeat})
    : super(key: ValueKey(_about(record).id));

  final Object record;

  /// Done by sliding to the right.
  final QuickAction? repeat;
  final Widget child;

  @override
  Widget build(BuildContext context) => SwipeActions(
    toRight: repeat,
    toLeft: QuickAction.clearing(
      Icons.delete_outline,
      'Supprimer',
      () => deleteRecord(context, record),
      destructive: true,
    ),
    child: Peekable(peek: () => _peek(context), child: child),
  );

  Peek _peek(BuildContext context) {
    final container = ProviderScope.containerOf(context, listen: false);
    final (id: _, :petId, :name) = _about(record);
    return Peek(
      title: name,
      insights: readPetRecords(container, petId).then(
        (records) => recordInsights(
          record,
          records,
          vets: vetNames(container),
          people: container.read(householdNamesProvider),
          unit: unitOf(container, petId),
          now: container.read(clockProvider)(),
        ),
      ),
      actions: [
        ?repeat,
        QuickAction(Icons.edit_outlined, 'Modifier', () => editRecord(context, record)),
        QuickAction(
          Icons.delete_outline,
          'Supprimer',
          () => deleteRecord(context, record),
          destructive: true,
        ),
      ],
    );
  }
}
