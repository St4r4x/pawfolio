import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../feeding.dart';
import '../../formatting.dart';
import '../../models/moment.dart';
import '../../models/pet.dart';
import '../../models/ration.dart';
import '../../moments.dart';
import '../../providers/clock_provider.dart';
import '../../providers/household_provider.dart';
import '../../providers/moments_provider.dart';
import '../../providers/pet_records_provider.dart';
import '../../providers/pets_provider.dart';
import '../../widgets/add_bar.dart';
import '../../widgets/async_body.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/record_icons.dart';
import '../../widgets/record_tile.dart';
import '../records/record_gestures.dart';
import '../records/records_scaffold.dart';
import 'moment_actions.dart';

/// "Repas et sorties", or only the meals of a pet nobody takes out.
String momentsTitle(String species) =>
    MomentKind.of(species).length == 1 ? 'Repas' : 'Repas et sorties';

/// When a pet was fed and taken out these last days, and by whom.
class MomentsScreen extends ConsumerWidget {
  const MomentsScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(petsProvider).value?.where((pet) => pet.id == petId).firstOrNull;
    final now = ref.watch(clockProvider)();
    return RecordsScaffold(
      title: momentsTitle(pet?.species ?? 'other'),
      petId: petId,
      bottomBar: BottomBar(
        child: Row(
          spacing: 12,
          children: [
            for (final kind in MomentKind.of(pet?.species ?? 'other'))
              Expanded(
                child: FilledButton.icon(
                  onPressed: pet == null || pet.isInMemory
                      ? null
                      : () => noteMoment(context, pet, kind),
                  icon: Icon(momentIcon(kind), size: 22),
                  label: Text(kind.label),
                ),
              ),
          ],
        ),
      ),
      body: AsyncBody(
        value: ref.watch(momentsProvider).whenData((all) => all.of(petId)),
        onRetry: () => ref.invalidate(momentsProvider),
        empty: EmptyState(
          illustration: const Icon(Icons.restaurant_outlined, size: 64),
          title: 'Rien de noté ces derniers jours',
          subtitle:
              'Un toucher quand ${pet?.name ?? 'ton animal'} a mangé, et tout le foyer sait à '
              "quelle heure, et qui s'en est occupé.",
        ),
        builder: (moments) => _Days(
          moments,
          pet: pet,
          records: ref.watch(petRecordsProvider(petId)).value,
          names: ref.watch(householdNamesProvider),
          now: now,
        ),
      ),
    );
  }
}

/// [moments], under the day they are from.
class _Days extends StatelessWidget {
  const _Days(
    this.moments, {
    required this.pet,
    required this.records,
    required this.names,
    required this.now,
  });

  final List<Moment> moments;
  final Pet? pet;
  final PetRecords? records;
  final Map<String, String> names;
  final DateTime now;

  /// "Aujourd'hui : 1 repas sur 2, 1 sortie"
  String get _today {
    final meals = moments.countToday(MomentKind.meal, now: now);
    final walks = moments.countToday(MomentKind.walk, now: now);
    final planned = records?.ration?.meals;
    return [
      '$meals\u00a0repas${planned == null || planned < meals ? '' : ' sur $planned'}',
      if (walks > 0) walks == 1 ? '1\u00a0sortie' : '$walks\u00a0sorties',
    ].join(', ');
  }

  /// What to put in the bowl, when it is known.
  String? get _bowl => switch ((pet, records?.ration, records?.weights.firstOrNull)) {
    (final pet?, final Ration ration, final weight?) => switch (DailyRation.of(
      pet,
      ration,
      weight.weightKg,
      now: now,
    )) {
      final daily? => '${daily.amountLabel} par jour, ${daily.mealsLabel}.',
      null => null,
    },
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final byDay = <DateTime, List<Moment>>{};
    for (final moment in moments) {
      byDay.putIfAbsent(DateUtils.dateOnly(moment.at), () => []).add(moment);
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final MapEntry(key: day, value: moments) in byDay.entries) ...[
          Semantics(
            header: true,
            child: Text(
              capitalized(switch (daysUntil(day, now: now)) {
                0 => "aujourd'hui",
                -1 => 'hier',
                _ => weekdayDate(day),
              }),
              style: theme.textTheme.titleLarge,
            ),
          ),
          if (daysUntil(day, now: now) == 0) Text(_today, style: muted),
          const SizedBox(height: 12),
          TileCard(
            key: ValueKey(day),
            tiles: [
              for (final moment in moments)
                RecordGestures(
                  moment,
                  child: RecordTile(
                    icon: momentIcon(moment.kind),
                    title: moment.kind.label,
                    details: [if (moment.notedBy(names) case final name?) 'Par $name'],
                    date: timeLabel(TimeOfDay.fromDateTime(moment.at)),
                    onEdit: () => editRecord(context, moment),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 28),
        ],
        Text(
          ['Pawfolio garde les 7 derniers jours.', ?_bowl].join('\n'),
          style: muted,
        ),
      ],
    );
  }
}
