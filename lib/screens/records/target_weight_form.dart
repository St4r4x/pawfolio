import 'package:flutter/material.dart';

import '../../formatting.dart';
import '../../providers/pets_provider.dart';
import '../../weights.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/delete_record_button.dart';
import '../../widgets/labeled_field.dart';

class TargetWeightForm extends StatefulWidget {
  const TargetWeightForm({required this.petId, this.existing, super.key});

  final String petId;
  final WeightRange? existing;

  @override
  State<TargetWeightForm> createState() => _TargetWeightFormState();
}

class _TargetWeightFormState extends State<TargetWeightForm> {
  late final _min = _controller(widget.existing?.min);
  late final _max = _controller(widget.existing?.max);

  static TextEditingController _controller(double? weight) =>
      TextEditingController(text: weight == null ? null : decimal(weight));

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  String? _validate() => switch ((parseWeight(_min.text), parseWeight(_max.text))) {
    (final min?, final max?) =>
      min <= max ? null : 'Le minimum doit être plus petit que le maximum.',
    _ => 'Indique les deux poids, par exemple 4 et 4,5.',
  };

  Widget _field(String label, TextEditingController controller) => Expanded(
    child: LabeledField(
      label: label,
      child: TextField(
        controller: controller,
        decoration: const InputDecoration(suffixText: 'kg'),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AppFormSheet(
      title: 'Poids cible',
      petId: widget.petId,
      validate: _validate,
      onSave: (container) async {
        await container.read(petsRepositoryProvider).setTargetWeight(
          widget.petId,
          (min: parseWeight(_min.text)!, max: parseWeight(_max.text)!),
        );
        container.invalidate(petsProvider);
      },
      footer: existing == null
          ? null
          : DeleteRecordButton(
              label: 'Retirer la cible',
              deletedMessage: 'Poids cible retiré',
              onDelete: (container) =>
                  container.read(petsRepositoryProvider).setTargetWeight(widget.petId, null),
              onRestore: (container) =>
                  container.read(petsRepositoryProvider).setTargetWeight(widget.petId, existing),
              refreshes: [petsProvider],
            ),
      fields: [
        Row(
          spacing: 12,
          children: [_field('Minimum', _min), _field('Maximum', _max)],
        ),
        Text(
          "Demande la bonne fourchette à ton véto : elle dépend de l'âge, de la race et de la "
          'silhouette.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
