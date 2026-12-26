import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../doses.dart';
import '../../../formatting.dart';
import '../../../models/treatment.dart';
import '../../../providers/clock_provider.dart';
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
                  ? "Tant que tu ne choisis pas de fin"
                  : "Jusqu'au ${shortDate(lastDay)} inclus",
              icon: Icons.event_outlined,
            ),
        ],
      ),
    );
  }
}

/// Which days a treatment is given on, once it has started: [every] so many days, on these
/// [weekdays], or every day without either.
class CourseDays {
  const CourseDays({this.every, this.weekdays = const []});

  factory CourseDays.of(Treatment? treatment) => treatment == null
      ? const CourseDays()
      : CourseDays(every: treatment.everyDays, weekdays: treatment.weekdays);

  final int? every;
  final List<int> weekdays;

  Treatment _course({required DateTime from, DateTime? until}) => Treatment(
    id: '',
    petId: '',
    type: '',
    name: '',
    dateGiven: from,
    lastDay: until,
    doseTimes: const [TimeOfDay(hour: 8, minute: 0)],
    everyDays: every,
    weekdays: weekdays,
  );

  /// What is wrong with them for a treatment that lasts this long, or null.
  String? problem({required DateTime from, DateTime? until}) =>
      _course(from: from, until: until).firstDayFrom(from) == null
      ? 'Aucun des jours choisis ne tombe pendant le traitement.'
      : null;

  /// The next days it is given on: the first ones, unless they are over.
  Iterable<DateTime> next({required DateTime from, required DateTime now, DateTime? until}) =>
      _course(from: from, until: until)
          .dosesToCome(now: now)
          .map((dose) => dose.day)
          // Yesterday's can still be given in the morning.
          .skipWhile((day) => daysUntil(day, now: now) < 0);
}

enum _Days { all, everyOther, some }

/// Which days a treatment is given: every day, most often.
class DaysField extends ConsumerWidget {
  const DaysField({
    required this.days,
    required this.from,
    required this.until,
    required this.onChanged,
    super.key,
  });

  final CourseDays days;

  /// The first day of the treatment, and the last if there is one.
  final DateTime from;
  final DateTime? until;
  final ValueChanged<CourseDays> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CourseDays(:every, :weekdays) = days;
    final next = days
        .next(from: from, until: until, now: ref.watch(clockProvider)())
        .take(3).toList();
    return LabeledField(
      label: 'Jours',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChoiceChips(
            options: {
              _Days.all: 'Chaque jour',
              // Another number may come from a later version of the app.
              _Days.everyOther: every == null || every == 2
                  ? 'Un jour sur deux'
                  : 'Tous les $every jours',
              _Days.some: 'Certains jours',
            },
            value: switch (days) {
              CourseDays(every: _?) => _Days.everyOther,
              CourseDays(weekdays: [_, ...]) => _Days.some,
              _ => _Days.all,
            },
            onChanged: (choice) => switch (choice) {
              _Days.all => onChanged(const CourseDays()),
              _Days.everyOther => onChanged(CourseDays(every: every ?? 2)),
              _Days.some when weekdays.isEmpty => onChanged(CourseDays(weekdays: [from.weekday])),
              _Days.some => null,
            },
          ),
          if (weekdays.isNotEmpty)
            Wrap(
              spacing: 8,
              children: [
                for (final (index, name) in weekdayNames.indexed)
                  if (index + 1 case final day)
                    FilterChip(
                      label: Text('${name.substring(0, 3)}.', semanticsLabel: name),
                      // The theme only knows about the other kind of chip.
                      labelStyle: weekdays.contains(day)
                          ? Theme.of(context).chipTheme.secondaryLabelStyle
                          : null,
                      selected: weekdays.contains(day),
                      onSelected: (selected) {
                        final chosen = [
                          for (var other = 1; other <= 7; other++)
                            if (other == day ? selected : weekdays.contains(other)) other,
                        ];
                        // The last one stays: a treatment is given on some day.
                        if (chosen.isEmpty) return;
                        onChanged(
                          chosen.length == 7 ? const CourseDays() : CourseDays(weekdays: chosen),
                        );
                      },
                    ),
              ],
            ),
          if ((every != null || weekdays.isNotEmpty) && next.isNotEmpty)
            NoticeLine(
              '${capitalized(listLabel([for (final day in next) shortWeekdayDate(day)]))}'
              '${next.length < 3 ? '' : '…'}',
              icon: Icons.event_repeat_outlined,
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

/// The times a treatment is given at, on each of its days.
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
          NoticeLine('Rappel à ${timesLabel(times)}'),
      ],
    ),
  );
}
