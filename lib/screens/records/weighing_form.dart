import 'package:flutter/material.dart';

import '../../formatting.dart';
import '../../models/pet.dart';
import '../../providers/pets_provider.dart';
import '../../weights.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/date_field.dart';
import '../../widgets/labeled_field.dart';

/// How often to be reminded to weigh a pet.
class WeighingForm extends StatefulWidget {
  const WeighingForm({required this.pet, required this.lastWeighing, super.key});

  final Pet pet;
  final DateTime lastWeighing;

  @override
  State<WeighingForm> createState() => _WeighingFormState();
}

class _WeighingFormState extends State<WeighingForm> {
  late WeighingRhythm? _every = widget.pet.weighing?.every;

  /// Chosen again as it was, it keeps the date it may have been postponed to. Otherwise
  /// it starts today: a pet that nobody weighed for a year isn't eleven months late.
  WeighingPlan? get _plan => switch (_every) {
    null => null,
    final every when every == widget.pet.weighing?.every => widget.pet.weighing,
    final every => (every: every, from: DateUtils.dateOnly(DateTime.now())),
  };

  @override
  Widget build(BuildContext context) => AppFormSheet(
    title: 'Rappel de pesée',
    petId: widget.pet.id,
    validate: () => null,
    onSave: (container) async {
      await container.read(petsRepositoryProvider).setWeighing(widget.pet.id, _plan);
      container.invalidate(petsProvider);
    },
    fields: [
      LabeledField(
        label: 'Me le rappeler',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ChoiceChips<WeighingRhythm?>(
              options: {
                for (final every in WeighingRhythm.values) every: every.label,
                null: 'Jamais',
              },
              value: _every,
              onChanged: (every) => setState(() => _every = every),
            ),
            if (_plan case final plan?)
              NoticeLine(
                'Prochaine pesée le ${shortDate(nextWeighing(plan, last: widget.lastWeighing))}',
              )
            else
              const NoticeLine('Pas de rappel', icon: Icons.notifications_off_outlined),
          ],
        ),
      ),
    ],
  );
}
