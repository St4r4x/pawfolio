import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../body_shape.dart';
import '../../formatting.dart';
import '../../providers/pets_provider.dart';
import '../../providers/weight_entries_provider.dart';
import '../../reminders.dart';
import '../../weights.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/record_tile.dart';
import 'body_shape_form.dart';
import 'record_gestures.dart';
import 'records_scaffold.dart';
import 'weight_form.dart';
import 'widgets/weight_summary.dart';

class WeightScreen extends ConsumerWidget {
  const WeightScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(petsProvider).value?.where((pet) => pet.id == petId).firstOrNull;
    return RecordsScaffold(
      title: 'Poids',
      petId: petId,
      onAdd: () => showFormSheet(context, WeightForm(petId: petId)),
      body: AsyncBody(
        value: ref.watch(weightEntriesProvider(petId)),
        onRetry: () => ref.invalidate(weightEntriesProvider(petId)),
        empty: EmptyState(
          illustration: const LineIllustration('no_weight_entries'),
          title: 'Aucune pesée enregistrée',
          subtitle: 'Ajoute la première pesée avec le bouton ci-dessous.',
          // Needs no scales.
          action: pet == null || !hasBodyShape(pet)
              ? null
              : OutlinedButton(
                  onPressed: () => showFormSheet(context, BodyShapeForm(pet: pet)),
                  child: Text(switch (pet.bodyCheck) {
                    null => 'Vérifier sa silhouette',
                    final check => 'Silhouette : ${check.shape.label.toLowerCase()}',
                  }),
                ),
        ),
        builder: (entries) => RecordList(
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PendingReminders(petId: petId, source: ReminderSource.weighing, next: null),
              WeightSummary(petId: petId, entries: entries, pet: pet),
              const SizedBox(height: 28),
              Text('Pesées', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
            ],
          ),
          tiles: [
            for (final entry in entries)
              RecordGestures(
                entry,
                child: RecordTile(
                  icon: Icons.monitor_weight_outlined,
                  title: WeightUnit.of(pet?.species).label(entry.weightKg),
                  details: [shortDate(entry.recordedAt)],
                  onEdit: () => editRecord(context, entry),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
