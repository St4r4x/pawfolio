import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../formatting.dart';
import '../../models/favorite_vet.dart';
import '../../models/pet_document.dart';
import '../../models/vet_visit.dart';
import '../../providers/documents_provider.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/vet_visits_provider.dart';
import '../../reminders.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/record_tile.dart';
import 'record_gestures.dart';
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
        builder: (visits) {
          Widget tile(VetVisit visit) => RecordGestures(
            visit,
            child: RecordTile(
              icon: Icons.medical_services_outlined,
              title: visit.reason,
              details: [
                withTime(shortDate(visit.visitDate), visit.time),
                if (visit.price case final price?) paidLabel(price, visit.reimbursed),
                ?vetNames[visit.vetId],
                if (visit.isOver())
                  ?visit.notes
                else if (visit.questions case final questions when questions.isNotEmpty)
                  'À demander : ${questions.join(' · ')}',
                ?documentCountLabel(documents, (source: DocumentSource.vetVisit, id: visit.id)),
              ],
              onEdit: () => editRecord(context, visit),
            ),
          );
          // The next one first, while past ones start with the most recent.
          final upcoming = visits.where((visit) => !visit.isOver()).toList()
            ..sort((a, b) => compareDates((a.visitDate, a.time), (b.visitDate, b.time)));
          final past = <int, List<VetVisit>>{};
          for (final visit in visits.where((visit) => visit.isOver())) {
            past.putIfAbsent(visit.visitDate.year, () => []).add(visit);
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (upcoming.isNotEmpty)
                RecordSection(
                  title: 'À venir',
                  tiles: [for (final visit in upcoming) tile(visit)],
                  next: past.isEmpty ? null : 'Passés',
                ),
              for (final MapEntry(key: year, value: past) in past.entries) ...[
                _Year(year, spent: spentIn(year, visits)),
                TileCard(key: ValueKey(year), tiles: [for (final visit in past) tile(visit)]),
                const SizedBox(height: 20),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// A year, and what its visits cost.
class _Year extends StatelessWidget {
  const _Year(this.year, {required this.spent});

  final int year;
  final double? spent;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium!.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('$year', style: style),
          if (spent case final spent?) Text('Total : ${priceLabel(spent)}', style: style),
        ],
      ),
    );
  }
}
