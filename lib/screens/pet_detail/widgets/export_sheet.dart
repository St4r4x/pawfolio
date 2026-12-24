import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../error_message.dart';
import '../../../export/pet_exporter.dart';
import '../../../models/pet.dart';

const _options = [
  (icon: Icons.picture_as_pdf_outlined, label: 'Exporter en PDF', format: 'pdf'),
  (icon: Icons.table_chart_outlined, label: 'Exporter en CSV', format: 'csv'),
  (icon: Icons.data_object, label: 'Exporter en JSON', format: 'json'),
];

void showExportSheet(BuildContext context, Pet pet) {
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in _options)
            ListTile(
              leading: Icon(option.icon),
              title: Text(option.label),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                try {
                  await container.read(petExporterProvider)(pet, option.format);
                } catch (error) {
                  messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
                }
              },
            ),
        ],
      ),
    ),
  );
}
