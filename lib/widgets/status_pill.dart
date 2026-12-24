import 'package:flutter/material.dart';

import '../reminders.dart';
import '../theme.dart';

/// A health status in a word or two. The words carry the meaning on
/// their own; the color only makes them faster to spot.
class StatusPill extends StatelessWidget {
  const StatusPill({required this.urgency, required this.label, super.key});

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
        maxLines: 1,
        style: Theme.of(context).textTheme.labelMedium!.copyWith(color: tone.strong),
      ),
    );
  }
}
