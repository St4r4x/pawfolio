import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../formatting.dart';
import '../../../insights.dart';
import '../../../providers/clock_provider.dart';
import '../../../providers/gesture_hint_provider.dart';
import '../../../providers/household_provider.dart';
import '../../../providers/pet_records_provider.dart';
import '../../../providers/pets_provider.dart';
import '../../../providers/vet_visits_provider.dart';
import '../../../reminders.dart';
import '../../../theme.dart';
import '../../../widgets/large_text.dart';
import '../../../widgets/peek.dart';
import '../../../widgets/pet_avatar.dart';
import '../../../widgets/quick_action.dart';
import '../../../widgets/record_icons.dart';
import '../../../widgets/swipe_actions.dart';
import '../../records/record_gestures.dart';
import 'reminder_actions.dart';

IconData reminderIcon(DueItem item) => switch (item.source) {
  ReminderSource.vaccination => Icons.vaccines_outlined,
  ReminderSource.treatment => Icons.medication_outlined,
  ReminderSource.vetVisit => Icons.medical_services_outlined,
  ReminderSource.weighing => Icons.monitor_weight_outlined,
  ReminderSource.stock || ReminderSource.food => Icons.inventory_2_outlined,
  ReminderSource.routine => careIcon(item.routine!.kind),
};

/// Which buttons a [ReminderTile] offers.
enum ReminderTileActions {
  /// None: it is too early to do anything.
  none,

  /// "Fait" only, at the end of the line.
  done,

  /// "Fait" and "Reporter", under the text.
  all,
}

/// One reminder, with the pet it is about. What its buttons do, sliding it does too, and
/// holding it down says more.
class ReminderTile extends ConsumerWidget {
  ReminderTile(this.item, {required this.actions, this.opensPet = true})
    : super(
        key: ValueKey((
          item.source,
          item.recordId,
          item.dose == null ? null : (item.dose!.day, item.dose!.number),
          // Done today, it may be back for tomorrow.
          item.routine == null ? null : item.dueDate,
        )),
      );

  final DueItem item;
  final ReminderTileActions actions;

  /// Whether tapping it opens the pet's page. False on that pet's own pages.
  final bool opensPet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canAct = actions != ReminderTileActions.none;
    return SwipeActions(
      // An appointment only has to be waited for.
      toRight: canAct && item.isReady && !item.isAppointment ? doneAction(context, item) : null,
      toLeft: canAct && item.canBePostponed ? postponeAction(context, item) : null,
      onSwiped: () => ref.read(gestureHintProvider.notifier).close(),
      child: Peekable(
        peek: () => _peek(context, ProviderScope.containerOf(context, listen: false)),
        child: _build(context, ref),
      ),
    );
  }

  Peek _peek(BuildContext context, ProviderContainer container) => Peek(
    title: '${item.title}, ${item.petName}',
    insights: readPetRecords(container, item.petId).then(
      (records) => reminderInsights(
        item,
        records,
        vets: vetNames(container),
        people: container.read(householdNamesProvider),
        unit: unitOf(container, item.petId),
        now: container.read(clockProvider)(),
      ),
    ),
    actions: [
      if (item.isReady) doneAction(context, item),
      if (item.canBePostponed) postponeAction(context, item),
      if (_editLabel case final label?)
        QuickAction(Icons.edit_outlined, label, () => editReminded(context, item)),
      // The others end by themselves, or are taken care of in their own form.
      if (item.canBePostponed)
        QuickAction.clearing(
          Icons.notifications_off_outlined,
          'Ne plus me le rappeler',
          () => stopReminding(context, item),
        ),
      if (item.food != null)
        QuickAction(
          Icons.scale_outlined,
          'Voir la ration',
          () => context.push('/pets/${item.petId}/ration'),
        )
      else if (opensPet)
        QuickAction(
          Icons.pets_outlined,
          'Voir ${item.petName}',
          () => context.push('/pets/${item.petId}'),
        ),
    ],
  );

  /// What the record behind it is called. Null without one, or when "Modifier" is already
  /// what its button says.
  String? get _editLabel => switch (item.source) {
    ReminderSource.vaccination => 'Modifier le vaccin',
    ReminderSource.treatment || ReminderSource.stock => 'Modifier le traitement',
    ReminderSource.routine => 'Modifier le soin',
    ReminderSource.food => 'Corriger ce qui reste',
    ReminderSource.vetVisit || ReminderSource.weighing => null,
  };

  Widget _build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tone = StatusColors.of(context).forUrgency(item.status);
    final pet = ref
        .watch(petsProvider)
        .value
        ?.where((pet) => pet.id == item.petId)
        .firstOrNull;
    // Nor end between a number and what it counts: "½", then "comprimé".
    final title = item.title.replaceAll(RegExp(r'(?<=[\d½¼¾⅐-⅞]) '), '\u00a0');

    // On the home screen, an appointment is only there to be remembered, until its day.
    final onHome = actions == ReminderTileActions.done;
    final isToday = item.urgency == ReminderUrgency.today;
    // Null while it is not known.
    final appointment = !item.isAppointment || onHome && !isToday
        ? null
        : ref
              .watch(vetVisitsProvider(item.petId))
              .value
              ?.where((visit) => visit.id == item.recordId)
              .firstOrNull;
    final questions = appointment?.questions ?? const <String>[];

    // Enlarged text needs the whole width: the button goes below it.
    final done = actions == ReminderTileActions.none || !item.isReady
        ? null
        : ReminderDoneButton(
            item,
            label: onHome && appointment != null && questions.isEmpty ? 'Noter mes questions' : null,
          );
    final inline = onHome && !item.isAppointment && !usesLargeText(context);
    final time = item.time;
    // Next to a button, there is little room left: "à 20 h" can only be today.
    final due = (inline && time != null && isToday
            ? 'à ${timeLabel(time)}'
            : dueLabel(item))
        // No line may start with the "h" of "20 h".
        .replaceAll(RegExp(' (?=h\\b)'), '\u00a0');
    final below = [
      if (!inline) ?done,
      if (actions == ReminderTileActions.all && item.canBePostponed)
        ReminderPostponeButton(item),
    ];
    final showDone = !(onHome && item.isAppointment && !isToday);

    final tile = ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          PetAvatar(species: pet?.species ?? 'other', radius: 23, photoUrl: pet?.photoUrl),
          Positioned(
            right: -5,
            bottom: -4,
            child: CircleAvatar(
              radius: 12,
              backgroundColor: colors.surfaceContainer,
              foregroundColor: colors.onSurface,
              child: Icon(reminderIcon(item), size: 15),
            ),
          ),
        ],
      ),
      title: Text(title),
      subtitle: Text.rich(
        TextSpan(
          text: '${item.petName} · ',
          children: [
            TextSpan(
              text: uncapitalized(due),
              style: TextStyle(color: tone.strong, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      trailing: inline ? done : null,
      onTap: opensPet ? () => context.push('/pets/${item.petId}') : null,
    );
    final showBelow = below.isNotEmpty && showDone;
    if (!showBelow && questions.isEmpty) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tile,
        // Lined up with the text above.
        if (questions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(78, 0, 16, 12),
            child: _Questions(questions),
          ),
        if (showBelow)
          Padding(
            padding: const EdgeInsets.fromLTRB(78, 0, 12, 12),
            child: Wrap(spacing: 8, runSpacing: 4, children: below),
          ),
      ],
    );
  }
}

/// What to ask the vet, to have it at hand in the consulting room.
class _Questions extends StatelessWidget {
  const _Questions(this.questions);

  final List<String> questions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          'À demander au véto',
          style: theme.textTheme.labelMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        for (final question in questions)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              const ExcludeSemantics(child: Text('•')),
              Expanded(child: Text(question)),
            ],
          ),
      ],
    );
  }
}
