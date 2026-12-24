import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../formatting.dart';
import '../../../providers/vet_visits_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/async_body.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/record_tile.dart';
import 'vet_visit_form.dart';

class VetVisitsTab extends ConsumerWidget {
  const VetVisitsTab({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: AsyncBody(
        value: ref.watch(vetVisitsProvider(petId)),
        onRetry: () => ref.invalidate(vetVisitsProvider(petId)),
        empty: const EmptyState(
          illustration: LineIllustration('no_vet_visits'),
          title: 'Aucun rendez-vous enregistré',
          subtitle: 'Ajoute le premier rendez-vous avec le bouton + ci-dessous.',
        ),
        builder: (visits) => RecordList(
          tiles: [
            for (final visit in visits)
              RecordTile(
                icon: Icons.medical_services_outlined,
                title: visit.reason,
                details: [
                  shortDate(visit.visitDate), ?visit.notes
                ],
                onEdit: () =>
                    showFormSheet(context, VetVisitForm(petId: petId, existing: visit)),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Ajouter',
        onPressed: () => showFormSheet(context, VetVisitForm(petId: petId)),
        child: const Icon(Icons.add),
      ),
    );
  }
}
