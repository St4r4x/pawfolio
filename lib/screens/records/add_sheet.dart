import 'package:flutter/material.dart';

import '../../heats.dart';
import '../../models/pet.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../album/album_photo_form.dart';
import 'care_routine_form.dart';
import 'expense_form.dart';
import 'heat_form.dart';
import 'journal_form.dart';
import 'treatment_form.dart';
import 'vaccination_form.dart';
import 'vet_visit_form.dart';
import 'weight_form.dart';

/// Asks what to add, then opens its form, or the camera for a photo. With several [pets] it can be for, which one
/// comes first.
Future<void> showAddSheet(BuildContext context, List<Pet> pets) async {
  final add = await showModalBottomSheet<Future<void> Function(BuildContext)>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AddSheet(pets),
  );
  if (add != null && context.mounted) await add(context);
}

class _AddSheet extends StatefulWidget {
  const _AddSheet(this.pets);

  final List<Pet> pets;

  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  late Pet _pet = widget.pets.first;

  /// Closes the sheet first: [add] has its own.
  Widget _choice(IconData icon, String label, Future<void> Function(BuildContext) add) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    onTap: () => Navigator.of(context).pop(add),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text('Ajouter', style: Theme.of(context).textTheme.titleLarge),
                if (widget.pets.length > 1)
                  ChoiceChips(
                    options: {for (final pet in widget.pets) pet: pet.name},
                    value: _pet,
                    onChanged: (pet) => setState(() => _pet = pet),
                  ),
              ],
            ),
          ),
          for (final (icon, label, form) in [
            (Icons.vaccines_outlined, 'Un vaccin', VaccinationForm(petId: _pet.id)),
            (Icons.medication_outlined, 'Un traitement', TreatmentForm(petId: _pet.id)),
            (Icons.medical_services_outlined, 'Un rendez-vous', VetVisitForm(petId: _pet.id)),
            (Icons.monitor_weight_outlined, 'Une pesée', WeightForm(petId: _pet.id)),
            (Icons.edit_note, 'Un symptôme, une observation', JournalForm(petId: _pet.id)),
            (Icons.spa_outlined, 'Un soin courant', CareRoutineForm(petId: _pet.id)),
            if (canBeInHeat(_pet)) (Icons.female, 'Des chaleurs', HeatForm(petId: _pet.id)),
            (Icons.savings_outlined, 'Une dépense', ExpenseForm(petId: _pet.id)),
          ])
            _choice(icon, label, (context) => showFormSheet(context, form)),
          _choice(
            Icons.add_a_photo_outlined,
            'Une photo pour son album',
            (context) => addToAlbum(context, _pet.id),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
