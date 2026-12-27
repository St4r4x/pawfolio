import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../error_message.dart';
import '../../../export/pet_exporter.dart';
import '../../../lost_pet.dart';
import '../../../models/pet.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../home/widgets/pet_form.dart';

/// What is done now and then with [pet], from its page: change it, say that it is lost, or
/// export what was noted.
void showPetSheet(BuildContext context, Pet pet) => showExportSheet(context, pet, canEdit: true);

/// [canEdit] adds the way to the pet's form.
void showExportSheet(BuildContext context, Pet pet, {bool canEdit = false}) {
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  showModalBottomSheet<void>(
    context: context,
    // Above the tabs too, when it is opened from the home screen.
    useRootNavigator: true,
    builder: (sheetContext) {
      Widget option(IconData icon, String label, String use, String format) => ListTile(
        leading: Icon(icon),
        title: Text(label),
        subtitle: Text(use),
        onTap: () async {
          Navigator.of(sheetContext).pop();
          try {
            await container.read(petExporterProvider)(pet, format);
          } catch (error) {
            messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
          }
        },
      );
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canEdit)
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: Text('Modifier ${pet.name}'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    showFormSheet(context, PetForm(existing: pet));
                  },
                ),
              option(
                Icons.picture_as_pdf_outlined,
                'Exporter en PDF',
                'À imprimer, ou à envoyer à un véto',
                'pdf',
              ),
              if (!pet.isInMemory)
                ListTile(
                  leading: const Icon(Icons.campaign_outlined),
                  title: Text(lostLabel(pet)),
                  subtitle: const Text('Une affiche à partager, et qui prévenir'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    context.push('/pets/${pet.id}/perdu');
                  },
                ),
              ExpansionTile(
                leading: const Icon(Icons.more_horiz),
                title: const Text('Autres formats'),
                iconColor: Theme.of(sheetContext).colorScheme.onSurface,
                textColor: Theme.of(sheetContext).colorScheme.onSurface,
                shape: const Border(),
                children: [
                  option(Icons.table_chart_outlined, 'Exporter en CSV', 'Pour un tableur', 'csv'),
                  option(
                    Icons.data_object,
                    'Exporter en JSON',
                    'Pour une autre application',
                    'json',
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
