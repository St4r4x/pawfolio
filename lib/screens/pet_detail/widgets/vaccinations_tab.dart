import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../formatting.dart';
import '../../../providers/vaccinations_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/async_body.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/record_tile.dart';
import 'vaccination_form.dart';

class VaccinationsTab extends ConsumerWidget {
  const VaccinationsTab({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: AsyncBody(
        value: ref.watch(vaccinationsProvider(petId)),
        onRetry: () => ref.invalidate(vaccinationsProvider(petId)),
        empty: const EmptyState(
          illustration: LineIllustration('no_vaccinations'),
          title: 'Aucun vaccin enregistré',
          subtitle: 'Ajoute le premier vaccin avec le bouton + ci-dessous.',
        ),
        builder: (vaccinations) => RecordList(
          tiles: [
            for (final vaccination in vaccinations)
              RecordTile(
                icon: Icons.vaccines_outlined,
                title: vaccination.name,
                details: [
                  'Fait le ${shortDate(vaccination.dateAdministered)}',
                  if (vaccination.nextDueDate case final due?) 'rappel le ${shortDate(due)}',
                  ?vaccination.notes,
                ],
                onEdit: () =>
                    showFormSheet(context, VaccinationForm(petId: petId, existing: vaccination)),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Ajouter',
        onPressed: () => showFormSheet(context, VaccinationForm(petId: petId)),
        child: const Icon(Icons.add),
      ),
    );
  }
}
