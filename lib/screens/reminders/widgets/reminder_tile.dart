import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../formatting.dart';
import '../../../providers/pets_provider.dart';
import '../../../reminders.dart';
import '../../../theme.dart';
import '../../../widgets/large_text.dart';
import '../../../widgets/pet_avatar.dart';
import 'reminder_actions.dart';

IconData reminderIcon(ReminderSource source) => switch (source) {
  ReminderSource.vaccination => Icons.vaccines_outlined,
  ReminderSource.treatment => Icons.medication_outlined,
  ReminderSource.vetVisit => Icons.medical_services_outlined,
  ReminderSource.weighing => Icons.monitor_weight_outlined,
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

/// One reminder, with the pet it is about.
class ReminderTile extends ConsumerWidget {
  const ReminderTile(this.item, {required this.actions, this.opensPet = true, super.key});

  final DueItem item;
  final ReminderTileActions actions;

  /// Whether tapping it opens the pet's page. False on that pet's own pages.
  final bool opensPet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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

    // Enlarged text needs the whole width: the button goes below it.
    final done = actions == ReminderTileActions.none || !item.isReady
        ? null
        : ReminderDoneButton(item);
    final inline = actions == ReminderTileActions.done && !usesLargeText(context);
    final time = item.time;
    // Next to a button, there is little room left: "à 20 h" can only be today.
    final due = (inline && time != null && item.urgency == ReminderUrgency.today
            ? 'à ${timeLabel(time)}'
            : dueLabel(item))
        // No line may start with the "h" of "20 h".
        .replaceAll(RegExp(' (?=h\\b)'), '\u00a0');
    final below = [
      if (!inline) ?done,
      if (actions == ReminderTileActions.all && !item.isAppointment && item.dose == null)
        ReminderPostponeButton(item),
    ];
    // On the home screen, an appointment is only there to be remembered.
    final showDone = !(actions == ReminderTileActions.done && item.isAppointment);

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
              child: Icon(reminderIcon(item.source), size: 15),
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
              text: due[0].toLowerCase() + due.substring(1),
              style: TextStyle(color: tone.strong, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      trailing: inline && showDone ? done : null,
      onTap: opensPet ? () => context.push('/pets/${item.petId}') : null,
    );
    if (below.isEmpty || !showDone) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tile,
        Padding(
          // Lined up with the text above.
          padding: const EdgeInsets.fromLTRB(78, 0, 12, 12),
          child: Wrap(spacing: 8, runSpacing: 4, children: below),
        ),
      ],
    );
  }
}
