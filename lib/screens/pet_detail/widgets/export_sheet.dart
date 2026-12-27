import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../error_message.dart';
import '../../../export/pet_exporter.dart';
import '../../../lost_pet.dart';
import '../../../models/pet.dart';

void showExportSheet(BuildContext context, Pet pet) {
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
