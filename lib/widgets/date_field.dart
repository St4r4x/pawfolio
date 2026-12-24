import 'package:flutter/material.dart';

import '../formatting.dart';
import 'choice_chips.dart';
import 'labeled_field.dart';

Future<DateTime?> _pickDate(BuildContext context, DateTime? initial, {DateTime? lastDate}) =>
    showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: lastDate ?? DateTime(2100),
    );

/// A date, shown in full and changed in the calendar.
class DateField extends StatelessWidget {
  const DateField({
    required this.label,
    required this.date,
    required this.onChanged,
    this.lastDate,
    super.key,
  });

  final String label;

  /// Null shows an invitation to choose one.
  final DateTime? date;
  final ValueChanged<DateTime> onChanged;
  final DateTime? lastDate;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final date = this.date;
    return LabeledField(
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final picked = await _pickDate(context, date, lastDate: lastDate);
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            suffixIcon: Icon(
              Icons.calendar_today_outlined,
              size: 20,
              color: colors.onSurfaceVariant,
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

enum _Due {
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
    super.key,
  });

  final DateTime from;
  final DateTime? dueDate;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    final dueDate = this.dueDate;
    return LabeledField(
      label: 'Prochain rappel',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChoiceChips<_Due>(
            options: const {
              _Due.oneMonth: '1 mois',
              _Due.threeMonths: '3 mois',
              _Due.oneYear: '1 an',
              _Due.other: 'Autre date',
              _Due.none: 'Aucun',
            },
            value: _Due.of(dueDate, from),
            onChanged: (due) async {
              switch (due) {
                case _Due.none:
                  onChanged(null);
                case _Due.other:
                  final picked = await _pickDate(context, dueDate);
                  if (picked != null) onChanged(picked);
                default:
                  onChanged(addMonths(from, due.months!));
              }
            },
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                dueDate == null
                    ? Icons.notifications_off_outlined
                    : Icons.notifications_outlined,
                size: 18,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(dueDate == null ? 'Pas de rappel' : 'Le ${shortDate(dueDate)}'),
            ],
          ),
        ],
      ),
    );
  }
}
