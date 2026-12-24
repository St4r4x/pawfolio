import 'package:flutter/material.dart';

import '../reminders.dart';
import '../theme.dart';

/// One reminder, on the home and reminders screens.
class ReminderTile extends StatelessWidget {
  const ReminderTile(this.item, {super.key});

  final DueItem item;

  @override
  Widget build(BuildContext context) {
    final tone = StatusColors.of(context).forUrgency(reminderUrgency(item.dueDate));
    return ListTile(
      leading: Icon(Icons.circle, size: 12, color: tone.strong),
      minLeadingWidth: 12,
      title: Text('${item.petName} · ${item.label}'),
      subtitle: Text(
        dueDateLabel(item.dueDate),
        style: Theme.of(context).textTheme.labelMedium!.copyWith(color: tone.strong),
      ),
    );
  }
}
