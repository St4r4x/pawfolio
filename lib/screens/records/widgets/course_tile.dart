import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../doses.dart';
import '../../../error_message.dart';
import '../../../formatting.dart';
import '../../../models/treatment.dart';
import '../../../providers/treatments_provider.dart';
import '../../../widgets/record_tile.dart';

/// A treatment under way, with today's doses to tick. Unlike a reminder, which only
/// shows the next one, this is also where one is ticked early or taken back.
class CourseTile extends StatefulWidget {
  const CourseTile(this.course, {required this.details, required this.onEdit, super.key});

  final Treatment course;

  /// Shown after what the treatment itself says.
  final List<String> details;
  final VoidCallback onEdit;

  @override
  State<CourseTile> createState() => _CourseTileState();
}

class _CourseTileState extends State<CourseTile> {
  bool _saving = false;

  Future<void> _tick(Dose dose, {required bool given}) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await setGiven(
        ProviderScope.containerOf(context, listen: false),
        widget.course,
        dose,
        given: given,
      );
      if (given) unawaited(HapticFeedback.mediumImpact());
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    final colors = Theme.of(context).colorScheme;
    final today = course.dosesOn(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RecordTile(
          icon: Icons.medication_outlined,
          title: course.name,
          details: [
            ?course.amount,
            course.rhythmLabel,
            course.periodLabel,
            ?course.progressLabel(),
            ...widget.details,
          ],
          onEdit: widget.onEdit,
        ),
        if (today.isNotEmpty)
          Padding(
            // Lined up with the text above.
            padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Donné aujourd'hui", style: Theme.of(context).textTheme.bodySmall),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final dose in today)
                      if (course.isGiven(dose) case final given)
                        FilterChip(
                          avatar: Icon(
                            given ? Icons.check : Icons.circle_outlined,
                            color: given ? colors.onPrimary : colors.onSurfaceVariant,
                          ),
                          label: Text(timeLabel(dose.time)),
                          // The theme only knows about the other kind of chip.
                          labelStyle: given
                              ? Theme.of(context).chipTheme.secondaryLabelStyle
                              : null,
                          selected: given,
                          onSelected: _saving ? null : (given) => _tick(dose, given: given),
                        ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
