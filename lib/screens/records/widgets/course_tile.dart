import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../doses.dart';
import '../../../error_message.dart';
import '../../../formatting.dart';
import '../../../models/treatment.dart';
import '../../../providers/household_provider.dart';
import '../../../providers/treatments_provider.dart';
import '../../../widgets/already_given.dart';
import '../../../widgets/record_tile.dart';

/// A treatment under way, with today's doses to tick. Unlike a reminder, which only
/// shows the next one, this is also where one is ticked early or taken back.
class CourseTile extends ConsumerStatefulWidget {
  const CourseTile(this.course, {required this.details, required this.onEdit, super.key});

  final Treatment course;

  /// Shown after what the treatment itself says.
  final List<String> details;
  final VoidCallback onEdit;

  @override
  ConsumerState<CourseTile> createState() => _CourseTileState();
}

class _CourseTileState extends ConsumerState<CourseTile> {
  bool _saving = false;

  Future<void> _tick(Dose dose, {required bool given}) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final course = widget.course;
    setState(() => _saving = true);
    try {
      final before = await setGiven(container, course, dose, given: given);
      if (before != null) {
        await showAlreadyGiven(messenger, container, course, before);
      } else if (given) {
        unawaited(HapticFeedback.mediumImpact());
      }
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
    final small = Theme.of(context).textTheme.bodySmall;
    final names = ref.watch(householdNamesProvider);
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
                Text("Donné aujourd'hui", style: small),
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
                if (names.isNotEmpty)
                  for (final dose in today)
                    if (course.tickOf(dose) case final tick?)
                      if (tickLabel(tick, names) case final label?)
                        Text('${timeLabel(dose.time)} : $label', style: small),
              ],
            ),
          ),
      ],
    );
  }
}
