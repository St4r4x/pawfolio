import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../motion.dart';
import '../../providers/reminders_provider.dart';
import '../../reminders.dart';
import '../../widgets/async_body.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/record_tile.dart';
import 'widgets/reminder_tile.dart';

const _sectionTitles = {
  ReminderUrgency.overdue: 'En retard',
  ReminderUrgency.today: "Aujourd'hui",
  ReminderUrgency.soon: 'Cette semaine',
  ReminderUrgency.later: 'Plus tard',
};

class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rappels')),
      body: AsyncBody(
        value: ref.watch(upcomingRemindersProvider),
        onRetry: () => ref.invalidate(upcomingRemindersProvider),
        empty: const EmptyState(
          illustration: LineIllustration('no_reminders'),
          title: 'Aucun rappel à venir',
          subtitle: 'Les vaccins, traitements et visites à venir apparaîtront ici.',
        ),
        builder: (items) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          children: AnimateList(
            interval: AppMotion.durationOrInstant(context, AppMotion.staggerStep),
            effects: [
              FadeEffect(
                duration: AppMotion.durationOrInstant(context, AppMotion.microDuration),
                curve: AppMotion.entranceCurve,
              ),
            ],
            children: [
              for (final MapEntry(key: urgency, value: title) in _sectionTitles.entries)
                if (items.where((item) => reminderUrgency(item.dueDate) == urgency).toList()
                    case final section when section.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(title, style: Theme.of(context).textTheme.titleLarge),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 28),
                    child: TileCard(
                      tiles: [
                        for (final item in section)
                          ReminderTile(
                            item,
                            actions: urgency == ReminderUrgency.later
                                ? ReminderTileActions.none
                                : ReminderTileActions.all,
                          ),
                      ],
                    ),
                  ),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
