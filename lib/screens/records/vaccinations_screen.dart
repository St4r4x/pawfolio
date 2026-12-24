import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../formatting.dart';
import '../../models/pet_document.dart';
import '../../providers/documents_provider.dart';
import '../../providers/vaccinations_provider.dart';
import '../../reminders.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/record_tile.dart';
import 'records_scaffold.dart';
import 'vaccination_form.dart';

class VaccinationsScreen extends ConsumerWidget {
  const VaccinationsScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A detail that can wait: the list doesn't.
    final documents = ref.watch(documentsProvider(petId)).value ?? const <PetDocument>[];
    return RecordsScaffold(
      title: 'Vaccins',
      petId: petId,
      onAdd: () => showFormSheet(context, VaccinationForm(petId: petId)),
      body: AsyncBody(
        value: ref.watch(vaccinationsProvider(petId)),
        onRetry: () => ref.invalidate(vaccinationsProvider(petId)),
        empty: const EmptyState(
          illustration: LineIllustration('no_vaccinations'),
          title: 'Aucun vaccin enregistré',
          subtitle: 'Ajoute le premier vaccin avec le bouton ci-dessous.',
        ),
        builder: (vaccinations) => RecordList(
          header: PendingReminders(petId: petId, source: ReminderSource.vaccination),
          tiles: [
            for (final vaccination in vaccinations)
              RecordTile(
                icon: Icons.vaccines_outlined,
                title: vaccination.name,
                details: [
                  'Fait le ${shortDate(vaccination.dateAdministered)}',
                  if (vaccination.nextDueDate case final due?) 'rappel le ${shortDate(due)}',
                  ?vaccination.notes,
                  ?documentCountLabel(documents, (source: ReminderSource.vaccination, id: vaccination.id)),
                ],
                onEdit: () =>
                    showFormSheet(context, VaccinationForm(petId: petId, existing: vaccination)),
              ),
          ],
        ),
      ),
    );
  }
}
