import 'package:flutter/material.dart';

import '../../../models/pet.dart';
import '../../../providers/pets_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/date_field.dart';
import '../../../widgets/delete_record_button.dart';

/// Keeps the page of a pet that died, and stops its reminders.
class MemoryForm extends StatefulWidget {
  const MemoryForm({required this.pet, super.key});

  final Pet pet;

  @override
  State<MemoryForm> createState() => _MemoryFormState();
}

class _MemoryFormState extends State<MemoryForm> {
  late DateTime _date = widget.pet.diedOn ?? DateTime.now();

  @override
  Widget build(BuildContext context) {
    final MemoryForm(:pet) = widget;
    return AppFormSheet(
      title: 'En souvenir de ${pet.name}',
      validate: () => switch (pet.birthDate) {
        final birth? when !pet.birthDateApproximate && _date.isBefore(birth) =>
          'Cette date est avant sa naissance.',
        _ => null,
      },
      onSave: (container) async {
        await container.read(petsRepositoryProvider).setDiedOn(pet.id, _date);
        container.invalidate(petsProvider);
      },
      footer: pet.diedOn == null
          ? null
          : DeleteRecordButton(
              Deletion(
                label: 'Reprendre ses rappels',
                destructive: false,
                done: '${pet.name} est de retour parmi tes animaux',
                delete: (container) =>
                    container.read(petsRepositoryProvider).setDiedOn(pet.id, null),
                restore: (container) =>
                    container.read(petsRepositoryProvider).setDiedOn(pet.id, pet.diedOn),
                refreshes: [petsProvider],
              ),
            ),
      fields: [
        Text(
          'Sa fiche, ses photos et son historique restent là, et ses rappels '
          "s'arrêtent. Tu pourras revenir en arrière.",
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        DateField(
          label: 'Date du décès',
          date: _date,
          lastDate: DateTime.now(),
          onChanged: (date) => setState(() => _date = date),
        ),
      ],
    );
  }
}
