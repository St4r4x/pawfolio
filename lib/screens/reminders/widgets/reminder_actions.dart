import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily, ProviderOrFamily;

import '../../../error_message.dart';
import '../../../food_bags.dart';
import '../../../formatting.dart';
import '../../../models/treatment.dart';
import '../../../models/vaccination.dart';
import '../../../models/vet_visit.dart';
import '../../../providers/care_routines_provider.dart';
import '../../../providers/pets_provider.dart';
import '../../../providers/reminders_provider.dart';
import '../../../providers/treatments_provider.dart';
import '../../../providers/vaccinations_provider.dart';
import '../../../providers/vet_visits_provider.dart';
import '../../../reminders.dart';
import '../../../widgets/delete_record_button.dart';
import '../../../widgets/quick_action.dart';
import '../../ration/bag_form.dart';
import '../../records/care_routine_actions.dart';
import '../../records/record_deletion.dart';
import '../../records/record_gestures.dart';
import '../../records/restock_form.dart';
import '../../records/treatment_form.dart';
import '../../records/vaccination_form.dart';
import '../../records/weight_form.dart';
import '../../../widgets/already_given.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/date_field.dart';

/// The main action on a reminder. A weighing opens its form, and so does what was bought.
/// For a vaccination or a treatment, "Fait" opens the new record already filled in: saving it is the second and last
/// tap. A dose has nothing to fill in, nor does what is done again and again: one tap is
/// enough. An appointment has nothing to renew, only details to change.
class ReminderDoneButton extends StatefulWidget {
  const ReminderDoneButton(this.item, {this.label, super.key});

  final DueItem item;

  /// In place of the usual one.
  final String? label;

  @override
  State<ReminderDoneButton> createState() => _ReminderDoneButtonState();
}

class _ReminderDoneButtonState extends State<ReminderDoneButton> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    return _ReminderButton(
      icon: _loading
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(_doneIcon(widget.item), size: 18),
      label: widget.label ?? doneLabel(widget.item),
      filled: true,
      onPressed: _loading
          ? null
          : () => settleReminder(
              context,
              widget.item,
              onLoading: (loading) {
                if (mounted) setState(() => _loading = loading);
              },
            ),
    );
  }
}

IconData _doneIcon(DueItem item) => switch (item.source) {
  ReminderSource.vetVisit => Icons.edit_outlined,
  ReminderSource.weighing => Icons.monitor_weight_outlined,
  _ => Icons.check,
};

/// The same as [ReminderDoneButton], for a line slid sideways or held down.
QuickAction doneAction(BuildContext context, DueItem item) => switch (item) {
  // The next one takes its place.
  DueItem(dose: _?) => QuickAction.clearing(
    _doneIcon(item),
    doneLabel(item),
    () => giveDoses(context, [item]),
  ),
  DueItem(:final routine?) => QuickAction.clearing(
    _doneIcon(item),
    doneLabel(item),
    () => doRoutine(context, routine, petName: item.petName),
  ),
  _ => QuickAction(_doneIcon(item), doneLabel(item), () => settleReminder(context, item)),
};

/// The same as [ReminderPostponeButton].
QuickAction postponeAction(BuildContext context, DueItem item) =>
    QuickAction(Icons.schedule, 'Reporter', () => postponeReminder(context, item));

/// Opens the record that [item] comes from, to change or delete it.
Future<void> editReminded(BuildContext context, DueItem item) =>
    _openForm(context, (container) async => recordForm(await _recordOf(container, item)));

/// Does what [ReminderDoneButton] is for. [onLoading] tells when the user has to wait.
Future<void> settleReminder(
  BuildContext context,
  DueItem item, {
  ValueChanged<bool>? onLoading,
}) => switch (item) {
  DueItem(dose: _?) => giveDoses(context, [item], onLoading: onLoading),
  DueItem(:final routine?) => doRoutine(
    context,
    routine,
    petName: item.petName,
    onLoading: onLoading,
  ),
  _ => _settleWithForm(context, item, onLoading),
};

/// The record behind [item]. It may be missing from the list already loaded when it was
/// added on another device.
Future<T> _find<T>(
  ProviderContainer container,
  DueItem item,
  FutureProviderFamily<List<T>, String> records,
  String Function(T record) idOf,
) async {
  final DueItem(:petId, :recordId) = item;
  bool isIt(T record) => idOf(record) == recordId;
  final loaded = await container.read(records(petId).future);
  return loaded.where(isIt).firstOrNull ??
      (await container.refresh(records(petId).future)).firstWhere(isIt);
}

Future<Object> _recordOf(ProviderContainer container, DueItem item) => switch (item.source) {
  ReminderSource.vaccination => _find<Vaccination>(container, item, vaccinationsProvider, (it) => it.id),
  ReminderSource.treatment ||
  ReminderSource.stock => _find<Treatment>(container, item, treatmentsProvider, (it) => it.id),
  ReminderSource.vetVisit => _find<VetVisit>(container, item, vetVisitsProvider, (it) => it.id),
  ReminderSource.routine => Future.value(item.routine!),
  ReminderSource.food => Future.value(item.food!),
  ReminderSource.weighing => throw ArgumentError.value(item, 'item', 'Comes from no record'),
};

Future<Widget> _formFor(ProviderContainer container, DueItem item) async {
  if (item.source == ReminderSource.weighing) return WeightForm(petId: item.petId);
  final record = await _recordOf(container, item);
  return switch (item.source) {
    ReminderSource.vaccination => VaccinationForm(
      petId: item.petId,
      renews: record as Vaccination,
    ),
    ReminderSource.stock => RestockForm(record as Treatment),
    ReminderSource.food => BagBoughtForm(record as FoodSupply),
    ReminderSource.treatment => TreatmentForm(petId: item.petId, renews: record as Treatment),
    _ => recordForm(record),
  };
}

/// Ticks the doses that [items] are about, all for the same pet. Returns whether it did,
/// for all of them. Taken back, the reminder is there again.
Future<bool> giveDoses(
  BuildContext context,
  List<DueItem> items, {
  ValueChanged<bool>? onLoading,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  Future<bool> attempt(DueItem item, {required bool given}) async {
    try {
      final before = await setGiven(container, item.course!, item.dose!, given: given);
      if (before == null) return true;
      await showAlreadyGiven(messenger, container, item.course!, before);
      return false;
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
      return false;
    }
  }

  onLoading?.call(true);
  final noted = [
    for (final item in items)
      if (await attempt(item, given: true)) item,
  ];
  onLoading?.call(false);
  if (noted.isEmpty) return false;
  unawaited(HapticFeedback.mediumImpact());
  // What was wrong with the others is said first.
  if (noted.length == items.length) messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        "${listLabel([for (final item in noted) item.label])} : c'est noté pour "
        '${noted.first.petName}.',
      ),
      duration: const Duration(seconds: 6),
      persist: false,
      action: SnackBarAction(
        label: 'Annuler',
        onPressed: () async {
          for (final item in noted) {
            await attempt(item, given: false);
          }
        },
      ),
    ),
  );
  return noted.length == items.length;
}

/// Opens the form that [load] gets ready, for [item]. Returns whether it was saved.
Future<bool> _openForm(
  BuildContext context,
  Future<Widget> Function(ProviderContainer container) load, {
  ValueChanged<bool>? onLoading,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  onLoading?.call(true);
  final Widget form;
  try {
    form = await load(container);
  } catch (error) {
    // Gone from the server: the reminder shouldn't be there either.
    container.invalidate(upcomingRemindersProvider);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          error is StateError ? "Ce rappel n'existe plus." : errorMessage(error),
        ),
      ),
    );
    return false;
  } finally {
    onLoading?.call(false);
  }
  return context.mounted && await showFormSheet(context, form);
}

Future<void> _settleWithForm(
  BuildContext context,
  DueItem item,
  ValueChanged<bool>? onLoading,
) async {
  // The button goes away with its reminder: what comes after saving can't rely on it.
  final messenger = ScaffoldMessenger.of(context);
  final saved = await _openForm(
    context,
    (container) => _formFor(container, item),
    onLoading: onLoading,
  );
  if (!saved || item.isAppointment) return;
  // Not waited for: the message matters more than the vibration.
  unawaited(HapticFeedback.mediumImpact());
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(
          item.isToBuy
              ? 'Stock noté pour ${item.petName}.'
              : "${item.label} : c'est noté pour ${item.petName}.",
        ),
      ),
    );
}

/// "Reporter": the reminder comes back in a day, a week, or on a date of choice. The
/// date it was really due stays in the record.
class ReminderPostponeButton extends StatelessWidget {
  const ReminderPostponeButton(this.item, {super.key});

  final DueItem item;

  @override
  Widget build(BuildContext context) => _ReminderButton(
    icon: const Icon(Icons.schedule, size: 18),
    label: 'Reporter',
    filled: false,
    onPressed: () => postponeReminder(context, item),
  );
}

/// Asks until when, then does what [ReminderPostponeButton] is for.
Future<void> postponeReminder(BuildContext context, DueItem item) async {
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final until = await showModalBottomSheet<DateTime>(
    context: context,
    useRootNavigator: true,
    builder: (_) => _PostponeSheet(item),
  );
  if (until == null) return;

  Future<void> snooze(DateTime until) async {
    final DueItem(:petId, :recordId) = item;
    switch (item.source) {
      case ReminderSource.vaccination:
        await container.read(vaccinationsRepositoryProvider).snooze(recordId, until);
        container.invalidate(vaccinationsProvider(petId));
      case ReminderSource.weighing:
        await container.read(petsRepositoryProvider).postponeWeighing(petId, until);
        container.invalidate(petsProvider);
      case ReminderSource.routine:
        await container.read(careRoutinesRepositoryProvider).postpone(recordId, until);
        container.invalidate(allCareRoutinesProvider);
      case ReminderSource.treatment:
      // Not offered for an appointment, nor for what there is to buy.
      case ReminderSource.vetVisit:
      case ReminderSource.stock:
      case ReminderSource.food:
        await container.read(treatmentsRepositoryProvider).snooze(recordId, until);
        container.invalidate(treatmentsProvider(petId));
    }
    container.invalidate(upcomingRemindersProvider);
  }

  Future<void> attempt(DateTime until, {SnackBar? then}) async {
    try {
      await snooze(until);
      messenger.clearSnackBars();
      if (then != null) messenger.showSnackBar(then);
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    }
  }

  await attempt(
    until,
    then: SnackBar(
      content: Text('Rappel reporté au ${dayMonth(until)}'),
      duration: const Duration(seconds: 6),
      // Flutter keeps a SnackBar with an action open until dismissed.
      persist: false,
      // Back to the date it was shown on, which may be an earlier postponing.
      action: SnackBarAction(label: 'Annuler', onPressed: () => attempt(item.dueDate)),
    ),
  );
}

/// Leaves [item] in the pet's records without its reminder. Something that is done again and
/// again is nothing but a reminder: it goes. Returns whether it did.
Future<bool> stopReminding(BuildContext context, DueItem item) async {
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    await (await _silencing(container, item)).run(messenger, container);
    return true;
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    return false;
  }
}

/// How to do it, and to undo it: with the record as it was.
Future<Deletion> _silencing(ProviderContainer container, DueItem item) async {
  final DueItem(:petId, :source) = item;
  Deletion silencing({
    required Future<void> Function(ProviderContainer container) delete,
    required Future<void> Function(ProviderContainer container) restore,
    required ProviderOrFamily records,
  }) => Deletion(
    label: 'Ne plus me le rappeler',
    done: '${item.label} : plus de rappel pour ${item.petName}',
    delete: delete,
    restore: restore,
    refreshes: [records, upcomingRemindersProvider],
    destructive: false,
  );

  if (source == ReminderSource.weighing) {
    final plan = (await container.read(petsProvider.future))
        .firstWhere((pet) => pet.id == petId)
        .weighing;
    return silencing(
      delete: (container) => container.read(petsRepositoryProvider).setWeighing(petId, null),
      restore: (container) => container.read(petsRepositoryProvider).setWeighing(petId, plan),
      records: petsProvider,
    );
  }
  return switch (await _recordOf(container, item)) {
    final Vaccination it => silencing(
      delete: (container) => container
          .read(vaccinationsRepositoryProvider)
          .setReminder(it.id, due: null, snoozedUntil: null),
      restore: (container) => container
          .read(vaccinationsRepositoryProvider)
          .setReminder(it.id, due: it.nextDueDate, snoozedUntil: it.snoozedUntil),
      records: vaccinationsProvider(petId),
    ),
    final Treatment it => silencing(
      delete: (container) => container
          .read(treatmentsRepositoryProvider)
          .setReminder(it.id, due: null, snoozedUntil: null),
      restore: (container) => container
          .read(treatmentsRepositoryProvider)
          .setReminder(it.id, due: it.nextDueDate, snoozedUntil: it.snoozedUntil),
      records: treatmentsProvider(petId),
    ),
    final other => recordDeletion(other),
  };
}

class _PostponeSheet extends StatelessWidget {
  const _PostponeSheet(this.item);

  final DueItem item;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Reporter « ${item.label} »',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          for (final (days, label) in [(1, "D'un jour"), (7, "D'une semaine")])
            if (postponedDate(item.dueDate, days) case final until)
              ListTile(
                title: Text(label),
                subtitle: Text(capitalized(weekdayDate(until))),
                onTap: () => Navigator.of(context).pop(until),
              ),
          ListTile(
            title: const Text('À une autre date'),
            subtitle: const Text('Choisir dans le calendrier'),
            onTap: () async {
              // Any earlier, it would not be postponed.
              final first = postponedDate(item.dueDate, 1);
              final until = await pickDate(
                context,
                postponedDate(item.dueDate, 7),
                firstDate: first,
                lastDate: addMonths(first, 12),
              );
              if (until != null && context.mounted) Navigator.of(context).pop(until);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

class _ReminderButton extends StatelessWidget {
  const _ReminderButton({
    required this.icon,
    required this.label,
    required this.filled,
    required this.onPressed,
  });

  final Widget icon;
  final String label;
  final bool filled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: filled ? colors.onPrimaryContainer : colors.onSurfaceVariant,
        backgroundColor: filled ? colors.primaryContainer : null,
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
      ),
      icon: icon,
      label: Text(label),
    );
  }
}
