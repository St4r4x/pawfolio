import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../formatting.dart';
import '../../models/care_routine.dart';
import '../../providers/care_routines_provider.dart';
import '../../providers/clock_provider.dart';
import '../../providers/household_provider.dart';
import '../../providers/pets_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/quick_action.dart';
import '../../widgets/record_icons.dart';
import '../../widgets/record_tile.dart';
import 'care_routine_actions.dart';
import 'care_routine_form.dart';
import 'record_gestures.dart';
import 'records_scaffold.dart';

/// What a pet's people do for it again and again, the next to do first.
class CareRoutinesScreen extends ConsumerWidget {
  const CareRoutinesScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(petsProvider).value?.where((pet) => pet.id == petId).firstOrNull;
    final now = ref.watch(clockProvider)();
    final names = ref.watch(householdNamesProvider);
    return RecordsScaffold(
      title: 'Soins courants',
      petId: petId,
      onAdd: () => showFormSheet(context, CareRoutineForm(petId: petId)),
      body: AsyncBody(
        value: ref.watch(careRoutinesProvider(petId)),
        onRetry: () => ref.invalidate(allCareRoutinesProvider),
        empty: const EmptyState(
          illustration: Icon(Icons.spa_outlined, size: 64),
          title: 'Aucun soin courant',
          subtitle:
              'Griffes, brossage, litière… Dis à quel rythme, et Pawfolio te le rappellera le '
              'moment venu.',
        ),
        builder: (routines) => RecordList(
          tiles: [
            for (final routine in routines)
              _tile(
                context,
                routine,
                petName: pet?.name ?? '',
                // Nothing is left to do for a pet that died.
                canDo: pet != null && !pet.isInMemory && !routine.isDoneToday(now: now),
                names: names,
                now: now,
              ),
          ],
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    CareRoutine routine, {
    required String petName,
    required bool canDo,
    required Map<String, String> names,
    required DateTime now,
  }) {
    final last = routine.doneOn;
    final by = names[routine.doneBy];
    void done() => doRoutine(context, routine, petName: petName);
    return RecordGestures(
      routine,
      repeat: canDo ? QuickAction(Icons.check, 'Fait', done) : null,
      child: RecordTile(
        icon: careIcon(routine.kind),
        title: routine.label,
        details: [
          routine.rhythm.label,
          if (last != null)
            'fait ${fromNowLabel(last, now: now)}${by == null ? '' : ' par $by'}',
        ],
        date: switch (daysUntil(routine.nextOn, now: now)) {
          < 0 => "Aujourd'hui",
          _ => capitalized(fromNowLabel(routine.nextOn, now: now)),
        },
        maxLines: null,
        onEdit: () => editRecord(context, routine),
        action: canDo
            ? TextButton.icon(
                onPressed: done,
                icon: const Icon(Icons.check, size: 18),
                label: Text('Fait', semanticsLabel: '${routine.label} : fait'),
              )
            : null,
      ),
    );
  }
}
