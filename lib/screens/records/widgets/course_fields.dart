import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../doses.dart';
import '../../../formatting.dart';
import '../../../providers/calendar_feed_provider.dart';
import '../../../widgets/choice_chips.dart';
import '../../../widgets/date_field.dart';
import '../../../widgets/labeled_field.dart';

enum _Length {
  once('Une fois'),
  fiveDays('5 jours', 5),
  sevenDays('7 jours', 7),
  tenDays('10 jours', 10),
  other('Autre durée'),
  endless('Sans fin');

  const _Length(this.label, [this.days]);

  final String label;
  final int? days;
}

/// How long a treatment lasts: one tap for the usual lengths, counted from [from].
class LengthField extends StatelessWidget {
  const LengthField({
    required this.from,
    required this.several,
    required this.lastDay,
    required this.onChanged,
    super.key,
  });

  final DateTime from;

  /// Whether it is given over several days, until [lastDay] if there is one.
  final bool several;
  final DateTime? lastDay;
  final void Function({required bool several, DateTime? lastDay}) onChanged;

  @override
  Widget build(BuildContext context) {
    final lastDay = this.lastDay;
    final days = lastDay == null ? null : daysUntil(lastDay, now: from) + 1;
    return LabeledField(
      label: 'Durée',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChoiceChips(
            options: {for (final length in _Length.values) length: length.label},
            value: switch (days) {
              _ when !several => _Length.once,
              null => _Length.endless,
              _ => _Length.values.where((length) => length.days == days).firstOrNull ?? _Length.other,
            },
            onChanged: (length) async {
              switch (length) {
                case _Length.once:
                  onChanged(several: false);
                case _Length.endless:
                  onChanged(several: true);
                case _Length.other:
                  final picked = await pickDate(
                    context,
                    lastDay ?? from,
                    firstDate: from,
                    helpText: 'Dernier jour du traitement',
                  );
                  if (picked != null) onChanged(several: true, lastDay: picked);
                default:
                  onChanged(
                    several: true,
                    lastDay: DateTime(from.year, from.month, from.day + length.days! - 1),
                  );
              }
            },
          ),
          if (several)
            NoticeLine(
              lastDay == null
                  ? 'Tous les jours, tant que tu ne choisis pas de fin'
                  : "Jusqu'au ${shortDate(lastDay)} inclus",
              icon: Icons.event_outlined,
            ),
        ],
      ),
    );
  }
}

/// What the clock says until someone changes it, by number of doses a day.
const usualDoseTimes = {
  1: [TimeOfDay(hour: 8, minute: 0)],
  2: [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
  3: [
    TimeOfDay(hour: 8, minute: 0),
    TimeOfDay(hour: 14, minute: 0),
    TimeOfDay(hour: 20, minute: 0),
  ],
};

/// The times a treatment is given at every day.
class DoseTimesField extends ConsumerWidget {
  const DoseTimesField({
    required this.times,
    required this.announced,
    required this.onChanged,
    super.key,
  });

  final List<TimeOfDay> times;

  /// Whether there still is something to announce. Not once it is over.
  final bool announced;

  /// Always receives them in order.
  final ValueChanged<List<TimeOfDay>> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LabeledField(
    label: 'Prises par jour',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChoiceChips(
          options: const {1: '1 fois', 2: '2 fois', 3: '3 fois'},
          value: times.length,
          onChanged: (count) {
            if (count != times.length) onChanged(usualDoseTimes[count]!);
          },
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final (index, time) in times.indexed)
              ActionChip(
                avatar: const Icon(Icons.schedule),
                label: Text(
                  timeLabel(time),
                  semanticsLabel: "${timeLabel(time)}, changer l'heure",
                ),
                onPressed: () async {
                  final picked = await pickTime(context, time);
                  if (picked == null) return;
                  onChanged([
                    for (final (other, time) in times.indexed) other == index ? picked : time,
                  ]..sort());
                },
              ),
          ],
        ),
        if (announced && ref.watch(remindersAnnouncedProvider))
          NoticeLine('Rappel vers ${timesLabel(times)}'),
      ],
    ),
  );
}
