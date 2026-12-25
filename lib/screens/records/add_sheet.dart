import 'package:flutter/material.dart';

import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import 'journal_form.dart';
import 'treatment_form.dart';
import 'vaccination_form.dart';
import 'vet_visit_form.dart';
import 'weight_form.dart';

/// Asks what to add, then opens its form. [pets] has the name of each pet it can be for,
/// by id: with several, which one comes first.
Future<void> showAddSheet(BuildContext context, Map<String, String> pets) async {
  final form = await showModalBottomSheet<Widget>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AddSheet(pets),
  );
  if (form != null && context.mounted) await showFormSheet(context, form);
}

class _AddSheet extends StatefulWidget {
  const _AddSheet(this.pets);

  final Map<String, String> pets;

  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  late String _petId = widget.pets.keys.first;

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
                    options: widget.pets,
                    value: _petId,
                    onChanged: (id) => setState(() => _petId = id),
                  ),
              ],
            ),
          ),
          for (final (icon, label, form) in [
            (Icons.vaccines_outlined, 'Un vaccin', VaccinationForm(petId: _petId)),
            (Icons.medication_outlined, 'Un traitement', TreatmentForm(petId: _petId)),
            (Icons.medical_services_outlined, 'Un rendez-vous', VetVisitForm(petId: _petId)),
            (Icons.monitor_weight_outlined, 'Une pesée', WeightForm(petId: _petId)),
            (Icons.edit_note, 'Un symptôme, une observation', JournalForm(petId: _petId)),
          ])
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () => Navigator.of(context).pop(form),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
