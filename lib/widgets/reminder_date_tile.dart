import 'package:flutter/material.dart';

import '../date_only.dart';

/// Optional reminder date in the vaccination and treatment sheets.
/// [onChanged] receives null when the user removes the reminder.
class ReminderDateTile extends StatelessWidget {
  const ReminderDateTile({
    required this.date,
    required this.onChanged,
    super.key,
  });

  final DateTime? date;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    final date = this.date;
    return ListTile(
      title: Text(
        date == null ? 'Pas de rappel' : 'Rappel le ${dateOnly(date)}',
      ),
      trailing: date == null
          ? const Icon(Icons.calendar_today)
          : IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Retirer le rappel',
              onPressed: () => onChanged(null),
            ),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date ?? DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked != null) onChanged(picked);
      },
    );
  }
}
