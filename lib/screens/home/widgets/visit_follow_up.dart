import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../formatting.dart';
import '../../../providers/clock_provider.dart';
import '../../../providers/visit_follow_up_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/pet_avatar.dart';
import '../../records/vet_visit_form.dart';

/// Offers to note what came out of a visit. Takes no room when there is none to complete.
class VisitFollowUp extends ConsumerWidget {
  const VisitFollowUp({this.margin = EdgeInsets.zero, super.key});

  final EdgeInsets margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:pet, :visit) = ref.watch(visitToCompleteProvider) ?? (pet: null, visit: null);
    if (pet == null || visit == null) return const SizedBox.shrink();
    final day = pastDayLabel(visit.visitDate, now: ref.watch(clockProvider)());
    return Padding(
      padding: margin,
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
          leading: PetAvatar(species: pet.species, radius: 22, photoUrl: pet.photoUrl),
          title: Text("Alors, qu'a dit le véto ?"),
          subtitle: Text(
            '${pet.name} · ${visit.reason}, $day. Note ses conseils et le prix, et prends '
            "l'ordonnance en photo.",
          ),
          trailing: IconButton(
            icon: const Icon(Icons.close, size: 20),
            tooltip: 'Ne plus proposer',
            onPressed: () => ref.read(settledVisitsProvider.notifier).add(visit.id),
          ),
          onTap: () => showFormSheet(context, VetVisitForm(petId: pet.id, existing: visit)),
        ),
      ),
    );
  }
}
