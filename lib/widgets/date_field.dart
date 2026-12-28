import 'package:flutter/material.dart';

import '../formatting.dart';
import 'choice_chips.dart';
import 'labeled_field.dart';

Future<DateTime?> pickDate(
  BuildContext context,
  DateTime? initial, {
  DateTime? firstDate,
  DateTime? lastDate,
  String? helpText,
}) {
  _leaveTextField();
  return showDatePicker(
    context: context,
    initialDate: initial ?? DateTime.now(),
    firstDate: firstDate ?? DateTime(2000),
    lastDate: lastDate ?? DateTime(2100),
    helpText: helpText,
  );
}

Future<TimeOfDay?> pickTime(BuildContext context, TimeOfDay initial) {
  _leaveTextField();
  return showTimePicker(
    context: context,
    initialTime: initial,
    // The app speaks French whatever the phone's language. On a phone set to 12 hours,
    // the clock would refuse "20" without asking for AM or PM.
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
  );
}

/// Puts the keyboard away for good: it would come back once the choice is made, over the rest
/// of the form. Anything else keeps the focus, for whoever goes through it with a keyboard.
void _leaveTextField() {
  final focus = FocusManager.instance.primaryFocus;
  if (focus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) focus!.unfocus();
}

/// A date, shown in full and changed in the calendar.
class DateField extends StatelessWidget {
  const DateField({
    required this.label,
    this.isOptional = false,
    required this.date,
    required this.onChanged,
    this.onCleared,
    this.firstDate,
    this.lastDate,
    super.key,
  });

  final String label;
  final bool isOptional;

  /// Null shows an invitation to choose one.
  final DateTime? date;
  final ValueChanged<DateTime> onChanged;

  /// Set when there may be none: called once it is taken away.
  final VoidCallback? onCleared;
  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final date = this.date;
    return LabeledField(
      label: label,
      isOptional: isOptional,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final picked = await pickDate(
            context,
            date,
            firstDate: firstDate,
            lastDate: lastDate,
          );
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            suffixIcon: date == null || onCleared == null
                ? Icon(Icons.calendar_today_outlined, size: 20, color: colors.onSurfaceVariant)
                : IconButton(
                    onPressed: onCleared,
                    tooltip: 'Enlever la date',
                    icon: const Icon(Icons.close, size: 20),
                  ),
          ),
          child: Text(
            date == null ? 'Choisir une date' : longDate(date),
            style: date == null ? TextStyle(color: colors.onSurfaceVariant) : null,
          ),
        ),
      ),
    );
  }
}

/// A time, shown as people say it and changed on a clock. [onChanged] receives
/// null once it is taken away.
class TimeField extends StatelessWidget {
  const TimeField({
    required this.label,
    this.isOptional = false,
    required this.time,
    required this.onChanged,
    this.placeholder = 'Choisir une heure',
    this.suggestion = const TimeOfDay(hour: 10, minute: 0),
    super.key,
  });

  final String label;
  final bool isOptional;
  final TimeOfDay? time;

  /// Shown without a time.
  final String placeholder;

  /// Where the clock starts without a time.
  final TimeOfDay suggestion;
  final ValueChanged<TimeOfDay?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final time = this.time;
    return LabeledField(
      label: label,
      isOptional: isOptional,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final picked = await pickTime(context, time ?? suggestion);
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            suffixIcon: time == null
                ? Icon(Icons.schedule, size: 20, color: colors.onSurfaceVariant)
                : IconButton(
                    onPressed: () => onChanged(null),
                    tooltip: "Enlever l'heure",
                    icon: const Icon(Icons.close, size: 20),
                  ),
          ),
          child: Text(
            time == null ? placeholder : timeLabel(time),
            style: time == null ? TextStyle(color: colors.onSurfaceVariant) : null,
          ),
        ),
      ),
    );
  }
}

/// Says when the phone will send a notification, under the field that decides it.
class NoticeLine extends StatelessWidget {
  const NoticeLine(this.text, {this.icon = Icons.notifications_outlined, super.key});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

enum _Due {
  advised(null),
  oneMonth(1),
  threeMonths(3),
  oneYear(12),
  other(null),
  none(null);

  const _Due(this.months);

  final int? months;

  static Iterable<_Due> get presets => values.where((due) => due.months != null);

  static _Due of(DateTime? dueDate, DateTime from) {
    if (dueDate == null) return none;
    for (final preset in presets) {
      if (DateUtils.isSameDay(dueDate, addMonths(from, preset.months!))) return preset;
    }
    return other;
  }
}

/// Keeps a reminder "in 1 year" one year away when the date it counts from
/// moves. A reminder set to some other date stays where it is.
DateTime? shiftDueDate(DateTime? dueDate, {required DateTime from, required DateTime to}) {
  final months = _Due.of(dueDate, from).months;
  return months == null ? dueDate : addMonths(to, months);
}

/// When to be reminded about a vaccination or treatment: one tap for the usual
/// intervals, counted from [from]. [onChanged] receives null for no reminder.
class DueDateField extends StatelessWidget {
  const DueDateField({
    required this.from,
    required this.dueDate,
    required this.onChanged,
    this.startsOver = false,
    this.advice,
    super.key,
  });

  /// A better day than the usual intervals, and why. Only offered: someone else, a vet most
  /// often, has the last word.
  final ({DateTime date, String why})? advice;

  /// Whether this is when to start a treatment over several days again. It announces
  /// its own doses in the meantime: "pas de rappel" would be wrong.
  final bool startsOver;
  final DateTime from;
  final DateTime? dueDate;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    final dueDate = this.dueDate;
    final due = _Due.of(dueDate, from);
    final advised = advice?.date;
    return LabeledField(
      label: startsOver ? 'À refaire' : 'Prochain rappel',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChoiceChips<_Due>(
            options: {
              // Once is enough, for a day that one of the others says too.
              if (advised != null && _Due.of(advised, from) == _Due.other)
                _Due.advised: 'Vers le ${dayMonth(advised)}',
              _Due.oneMonth: '1 mois',
              _Due.threeMonths: '3 mois',
              _Due.oneYear: '1 an',
              _Due.other: 'Autre date',
              _Due.none: startsOver ? 'Non' : 'Aucun',
            },
            value: due == _Due.other && DateUtils.isSameDay(dueDate, advised)
                ? _Due.advised
                : due,
            onChanged: (due) async {
              switch (due) {
                case _Due.none:
                  onChanged(null);
                case _Due.advised:
                  onChanged(advised);
                case _Due.other:
                  final picked = await pickDate(context, dueDate);
                  if (picked != null) onChanged(picked);
                default:
                  onChanged(addMonths(from, due.months!));
              }
            },
          ),
          if (dueDate != null)
            NoticeLine('Le ${shortDate(dueDate)}')
          else if (!startsOver)
            const NoticeLine('Pas de rappel', icon: Icons.notifications_off_outlined),
          if (advice != null) NoticeLine(advice!.why, icon: Icons.info_outline),
        ],
      ),
    );
  }
}
