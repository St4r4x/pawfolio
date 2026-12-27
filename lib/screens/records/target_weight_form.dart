import 'package:flutter/material.dart';

import '../../providers/pets_provider.dart';
import '../../weights.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/delete_record_button.dart';
import '../../widgets/weight_field.dart';

class TargetWeightForm extends StatefulWidget {
  const TargetWeightForm({required this.petId, required this.unit, this.existing, super.key});

  final String petId;
  final WeightUnit unit;
  final WeightRange? existing;

  @override
  State<TargetWeightForm> createState() => _TargetWeightFormState();
}

class _TargetWeightFormState extends State<TargetWeightForm> {
  late final _min = _controller(widget.existing?.min);
  late final _max = _controller(widget.existing?.max);

  TextEditingController _controller(double? weight) =>
      TextEditingController(text: weight == null ? null : widget.unit.number(weight));

  double? _parse(TextEditingController controller) => widget.unit.parse(controller.text);

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  String? _validate() => switch ((_parse(_min), _parse(_max))) {
    (final min?, final max?) =>
      min <= max ? null : 'Le minimum doit être plus petit que le maximum.',
    _ => 'Indique les deux poids, par exemple ${widget.unit.rangeExample}.',
  };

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
          (min: _parse(_min)!, max: _parse(_max)!),
        );
        container.invalidate(petsProvider);
      },
      footer: existing == null
          ? null
          : DeleteRecordButton(
              Deletion(
                label: 'Retirer la cible',
                done: 'Poids cible retiré',
                delete: (container) =>
                    container.read(petsRepositoryProvider).setTargetWeight(widget.petId, null),
                restore: (container) =>
                    container.read(petsRepositoryProvider).setTargetWeight(widget.petId, existing),
                refreshes: [petsProvider],
              ),
            ),
      fields: [
        Row(
          spacing: 12,
          children: [
            for (final (label, controller) in [('Minimum', _min), ('Maximum', _max)])
              Expanded(
                child: WeightField(label: label, unit: widget.unit, controller: controller),
              ),
          ],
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
