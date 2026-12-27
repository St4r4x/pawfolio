import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../doses.dart';
import '../../formatting.dart';
import '../../models/pet_document.dart';
import '../../models/treatment.dart';
import '../../providers/documents_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/treatments_provider.dart';
import '../../reminders.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/quick_action.dart';
import '../../widgets/record_tile.dart';
import 'record_gestures.dart';
import 'records_scaffold.dart';
import 'treatment_form.dart';
import 'widgets/course_tile.dart';

class TreatmentsScreen extends ConsumerWidget {
  const TreatmentsScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A detail that can wait: the list doesn't.
    final documents = ref.watch(documentsProvider(petId)).value ?? const <PetDocument>[];
    final inMemory = ref.watch(isInMemoryProvider(petId));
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
        builder: (treatments) {
          String? documentCount(Treatment treatment) =>
              documentCountLabel(documents, (source: DocumentSource.treatment, id: treatment.id));
          bool isUnderWay(Treatment treatment) => !inMemory && treatment.isUnderWay();
          final underWay = treatments.where(isUnderWay);
          final past = treatments.where((treatment) => !isUnderWay(treatment));
          final history = past.isEmpty ? null : 'Historique';
          // The last time of each. What is due soon can already be done again from its
          // reminder, right above.
          final last = <String, Treatment>{};
          for (final treatment in treatments) {
            final before = last[plainText(treatment.name)];
            if (before == null || treatment.dateGiven.isAfter(before.dateGiven)) {
              last[plainText(treatment.name)] = treatment;
            }
          }
          bool canRepeat(Treatment treatment) =>
              !inMemory &&
              last[plainText(treatment.name)] == treatment &&
              switch (treatment.snoozedUntil ?? treatment.nextDueDate) {
                final due? => reminderUrgency(due) == ReminderUrgency.later,
                null => true,
              };
          void repeat(Treatment treatment) =>
              showFormSheet(context, TreatmentForm(petId: petId, renews: treatment));
          return RecordList(
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PendingReminders(
                  petId: petId,
                  source: ReminderSource.treatment,
                  next: underWay.isEmpty ? history : null,
                ),
                if (underWay.isNotEmpty)
                  RecordSection(
                    title: 'En cours',
                    tiles: [
                      for (final course in underWay)
                        RecordGestures(
                          course,
                          child: CourseTile(
                            course,
                            details: [
                              if (course.price case final price?) paidLabel(price, course.reimbursed),
                              ?course.notes,
                              ?documentCount(course),
                            ],
                            onEdit: () => editRecord(context, course),
                          ),
                        ),
                    ],
                    next: history,
                  ),
              ],
            ),
            tiles: [
              for (final treatment in past)
                RecordGestures(
                  treatment,
                  repeat: canRepeat(treatment)
                      ? QuickAction(Icons.replay, 'Refaire', () => repeat(treatment))
                      : null,
                  child: RecordTile(
                    icon: Icons.medication_outlined,
                    title: treatment.name,
                    details: [
                      treatmentTypeLabels[treatment.type] ?? treatment.type,
                      ?treatment.amount,
                      treatment.isCourse
                          ? treatment.periodLabel
                          : 'fait le ${shortDate(treatment.dateGiven)}',
                      if (treatment.nextDueDate case final due? when !inMemory)
                        'rappel le ${shortDate(due)}',
                      if (treatment.price case final price?) paidLabel(price, treatment.reimbursed),
                      ?treatment.notes,
                      ?documentCount(treatment),
                    ],
                    onEdit: () => editRecord(context, treatment),
                    action: canRepeat(treatment)
                        ? TextButton.icon(
                            onPressed: () => repeat(treatment),
                            icon: const Icon(Icons.replay, size: 18),
                            label: Text('Refaire', semanticsLabel: 'Refaire ${treatment.name}'),
                          )
                        : null,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
