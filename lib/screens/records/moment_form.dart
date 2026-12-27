import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../formatting.dart';
import '../../models/moment.dart';
import '../../providers/moments_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/date_field.dart';
import '../../widgets/delete_record_button.dart';
import 'record_deletion.dart';

/// Puts a meal or a walk back at the time it was: it is often noted a while later.
class MomentForm extends StatefulWidget {
  const MomentForm(this.moment, {super.key});

  final Moment moment;

  @override
  State<MomentForm> createState() => _MomentFormState();
}

class _MomentFormState extends State<MomentForm> {
  late TimeOfDay? _time = TimeOfDay.fromDateTime(widget.moment.at);

  DateTime? get _at => switch ((_time, widget.moment.at)) {
    (null, _) => null,
    (final time?, final day) => DateTime(day.year, day.month, day.day, time.hour, time.minute),
  };

  @override
  Widget build(BuildContext context) {
    final moment = widget.moment;
    return AppFormSheet(
      title: switch (moment.kind) {
        MomentKind.meal => 'Modifier le repas',
        MomentKind.walk => 'Modifier la sortie',
      },
      petId: moment.petId,
      validate: () => switch (_at) {
        null => 'Choisis une heure.',
        final at when at.isAfter(DateTime.now()) => "Cette heure n'est pas encore passée.",
        _ => null,
      },
      onSave: (ProviderContainer container) async {
        await container.read(momentsRepositoryProvider).update(moment.movedTo(_at!));
        container.invalidate(momentsProvider);
      },
      footer: DeleteRecordButton(recordDeletion(moment)),
      fields: [
        TimeField(
          label: 'Heure, ${weekdayDate(moment.at)}',
          time: _time,
          onChanged: (time) => setState(() => _time = time),
        ),
      ],
    );
  }
}
