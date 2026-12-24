import 'package:flutter/material.dart';

import '../reminders.dart';
import '../theme.dart';

/// A pet's health status in a word or two. The words carry the meaning on
/// their own; the color only makes them faster to spot.
class StatusPill extends StatelessWidget {
  const StatusPill({required this.urgency, required this.label, super.key});

  /// The pill for a pet whose most pressing reminder has this [urgency].
  StatusPill.forPet(this.urgency, {super.key})
    : label = switch (urgency) {
        ReminderUrgency.overdue => 'En retard',
        ReminderUrgency.today || ReminderUrgency.soon => 'À prévoir',
        ReminderUrgency.later => 'À jour',
      };

  final ReminderUrgency urgency;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tone = StatusColors.of(context).forUrgency(urgency);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(color: tone.soft, shape: const StadiumBorder()),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium!.copyWith(color: tone.strong),
      ),
    );
  }
}
