import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../formatting.dart';
import '../../../providers/treatments_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/async_body.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/record_tile.dart';
import 'treatment_form.dart';

class TreatmentsTab extends ConsumerWidget {
  const TreatmentsTab({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: AsyncBody(
        value: ref.watch(treatmentsProvider(petId)),
        onRetry: () => ref.invalidate(treatmentsProvider(petId)),
        empty: const EmptyState(
          illustration: LineIllustration('no_treatments'),
          title: 'Aucun traitement enregistré',
          subtitle: 'Ajoute le premier traitement avec le bouton + ci-dessous.',
        ),
        builder: (treatments) => RecordList(
          tiles: [
            for (final treatment in treatments)
              RecordTile(
                icon: Icons.medication_outlined,
                title: treatment.name,
                details: [
                  treatmentTypeLabels[treatment.type] ?? treatment.type,
                  'fait le ${shortDate(treatment.dateGiven)}',
                  if (treatment.nextDueDate case final due?) 'rappel le ${shortDate(due)}',
                  ?treatment.notes,
                ],
                onEdit: () =>
                    showFormSheet(context, TreatmentForm(petId: petId, existing: treatment)),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Ajouter',
        onPressed: () => showFormSheet(context, TreatmentForm(petId: petId)),
        child: const Icon(Icons.add),
      ),
    );
  }
}
