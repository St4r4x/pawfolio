import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../formatting.dart';
import '../../models/pet_document.dart';
import '../../providers/documents_provider.dart';
import '../../providers/treatments_provider.dart';
import '../../reminders.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/record_tile.dart';
import 'records_scaffold.dart';
import 'treatment_form.dart';

class TreatmentsScreen extends ConsumerWidget {
  const TreatmentsScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A detail that can wait: the list doesn't.
    final documents = ref.watch(documentsProvider(petId)).value ?? const <PetDocument>[];
    return RecordsScaffold(
      title: 'Traitements',
      petId: petId,
      onAdd: () => showFormSheet(context, TreatmentForm(petId: petId)),
      body: AsyncBody(
        value: ref.watch(treatmentsProvider(petId)),
        onRetry: () => ref.invalidate(treatmentsProvider(petId)),
        empty: const EmptyState(
          illustration: LineIllustration('no_treatments'),
          title: 'Aucun traitement enregistré',
          subtitle: 'Ajoute le premier traitement avec le bouton ci-dessous.',
        ),
        builder: (treatments) => RecordList(
          header: PendingReminders(petId: petId, source: ReminderSource.treatment),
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
                  ?documentCountLabel(documents, (source: ReminderSource.treatment, id: treatment.id)),
                ],
                onEdit: () =>
                    showFormSheet(context, TreatmentForm(petId: petId, existing: treatment)),
              ),
          ],
        ),
      ),
    );
  }
}
