import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../formatting.dart';
import '../../models/favorite_vet.dart';
import '../../models/pet_document.dart';
import '../../providers/documents_provider.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/vet_visits_provider.dart';
import '../../reminders.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/record_tile.dart';
import 'records_scaffold.dart';
import 'vet_visit_form.dart';

class VetVisitsScreen extends ConsumerWidget {
  const VetVisitsScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A detail that can wait: the list doesn't.
    final documents = ref.watch(documentsProvider(petId)).value ?? const <PetDocument>[];
    final vetNames = {
      for (final vet in ref.watch(favoriteVetsProvider).value ?? const <FavoriteVet>[])
        vet.id: vet.clinic.name,
    };
    return RecordsScaffold(
      title: 'Rendez-vous',
      petId: petId,
      onAdd: () => showFormSheet(context, VetVisitForm(petId: petId)),
      body: AsyncBody(
        value: ref.watch(vetVisitsProvider(petId)),
        onRetry: () => ref.invalidate(vetVisitsProvider(petId)),
        empty: const EmptyState(
          illustration: LineIllustration('no_vet_visits'),
          title: 'Aucun rendez-vous enregistré',
          subtitle: 'Ajoute le premier rendez-vous avec le bouton ci-dessous.',
        ),
        builder: (visits) => RecordList(
          tiles: [
            for (final visit in visits)
              RecordTile(
                icon: Icons.medical_services_outlined,
                title: visit.reason,
                details: [
                  withTime(shortDate(visit.visitDate), visit.time),
                  ?vetNames[visit.vetId],
                  ?visit.notes,
                  ?documentCountLabel(documents, (source: ReminderSource.vetVisit, id: visit.id)),
                ],
                onEdit: () =>
                    showFormSheet(context, VetVisitForm(petId: petId, existing: visit)),
              ),
          ],
        ),
      ),
    );
  }
}
