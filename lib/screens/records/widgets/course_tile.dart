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
import '../../../reminders.dart';
import '../../../stock.dart';
import '../../../theme.dart';
import '../../../widgets/already_given.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/record_tile.dart';
import '../restock_form.dart';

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
    // Said nowhere else on this page for a treatment that skips days.
    final next = today.isEmpty ? course.dosesToCome().firstOrNull : null;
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
        if (next != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
            child: Text(
              'Prochaine prise : ${withTime(weekdayDate(next.day), next.time)}',
              style: small,
            ),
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
                for (final dose in today)
                  if (course.tickOf(dose) case final tick?)
                    // Alone, there is no telling oneself apart from anyone.
                    if (names.isNotEmpty || tick.sitter != null)
                      if (tickLabel(tick, names) case final label?)
                        Text('${timeLabel(dose.time)} : $label', style: small),
              ],
            ),
          ),
        if (course.stock != null) _StockLine(course),
      ],
    );
  }
}

/// What is left of [course], in the color of a reminder once it is time to buy some.
class _StockLine extends StatelessWidget {
  const _StockLine(this.course);

  final Treatment course;

  @override
  Widget build(BuildContext context) {
    final restock = DueItem.restock(course, petName: '');
    final style = Theme.of(context).textTheme.bodySmall!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(72, 0, 8, 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            [course.stockLabel!, if (restock != null && course.stock! > 0) _enoughFor(restock)].join(' · '),
            style: switch (restock?.urgency) {
              null || ReminderUrgency.later => style,
              final urgency => style.copyWith(
                color: StatusColors.of(context).forUrgency(urgency).strong,
                fontWeight: FontWeight.w700,
              ),
            },
          ),
          TextButton(
            style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 8)),
            onPressed: () => showFormSheet(context, RestockForm(course)),
            child: Text("J'en ai racheté", semanticsLabel: "J'ai racheté ${course.name}"),
          ),
        ],
      ),
    );
  }

  /// "pour 5 jours": the start is said already.
  static String _enoughFor(DueItem restock) => switch (daysUntil(restock.dueDate)) {
    <= 0 => 'pas assez',
    1 => "pour aujourd'hui",
    final days => 'pour $days jours',
  };
}
