import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../body_shape.dart';
import '../../../formatting.dart';
import '../../../models/pet.dart';
import '../../../models/weight_entry.dart';
import '../../../reminders.dart';
import '../../../theme.dart';
import '../../../weights.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/choice_chips.dart';
import '../../../widgets/status_pill.dart';
import '../body_shape_form.dart';
import '../target_weight_form.dart';
import '../weighing_form.dart';

enum _Period {
  threeMonths('3 mois', 3),
  oneYear('1 an', 12),
  all('Tout', null);

  const _Period(this.label, this.months);

  final String label;
  final int? months;

  /// Whether [entry] is recent enough. The future has no weighings to hide.
  bool contains(WeightEntry entry) =>
      months == null || daysUntil(entry.recordedAt, now: addMonths(DateTime.now(), -months!)) >= 0;
}

/// Where a pet's weight stands: the last weighing, the curve so far, and the
/// range to stay in.
class WeightSummary extends StatefulWidget {
  const WeightSummary({
    required this.petId,
    required this.entries,
    required this.pet,
    super.key,
  });

  final String petId;

  /// Most recent first, at least one.
  final List<WeightEntry> entries;

  /// Null while it loads.
  final Pet? pet;

  @override
  State<WeightSummary> createState() => _WeightSummaryState();
}

class _WeightSummaryState extends State<WeightSummary> {
  _Period _period = _Period.all;

  @override
  Widget build(BuildContext context) {
    final WeightSummary(:entries, :pet) = widget;
    final target = pet?.targetWeight;
    final unit = WeightUnit.of(pet?.species);
    final growing = pet?.isGrowing ?? false;
    final text = Theme.of(context).textTheme;
    final last = entries.first;
    final shown = entries.where(_period.contains).toList();
    // The target is the weight of an adult.
    final shownTarget = growing ? null : target;
    final status = shownTarget == null ? null : targetStatus(last.weightKg, shownTarget, unit: unit);
    final previous = (growing ? aMonthBefore(entries) : null) ?? entries.elementAtOrNull(1);

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(unit.label(last.weightKg), style: text.headlineMedium),
                    if (status != null) StatusPill(urgency: status.urgency, label: status.label),
                  ],
                ),
                Text(
                  [
                    'Le ${shortDate(last.recordedAt)}',
                    if (previous != null) weightChangeLabel(last, previous, unit: unit),
                  ].join(' · '),
                  style: text.bodySmall,
                ),
                if (growing && previous != null && last.weightKg < previous.weightKg)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 20,
                          color: StatusColors.of(context).forUrgency(ReminderUrgency.soon).strong,
                        ),
                        Expanded(
                          child: Text(
                            '${pet!.name} grandit encore : une perte de poids à cet âge mérite '
                            "l'avis de ton véto.",
                          ),
                        ),
                      ],
                    ),
                  ),
                if (!_Period.threeMonths.contains(entries.last)) ...[
                  const SizedBox(height: 12),
                  ChoiceChips(
                    options: {for (final period in _Period.values) period: period.label},
                    value: _period,
                    onChanged: (period) => setState(() => _period = period),
                  ),
                ],
                if (_days(shown) > 0)
                  _WeightChart(entries: shown, target: shownTarget, unit: unit)
                else if (entries.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      'Il faut deux pesées à des dates différentes pour tracer la courbe.',
                      style: text.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
          // Neither is of any use any more for a pet that died.
          if (pet == null || !pet.isInMemory) ...[
            const Divider(indent: 16, endIndent: 16),
            ListTile(
              title: Row(
                spacing: 8,
                children: [
                  const Flexible(child: Text('Poids cible')),
                  // Doubles as the key of the curve's zone.
                  if (shownTarget != null && _days(shown) > 0)
                    Container(
                      width: 16,
                      height: 12,
                      decoration: BoxDecoration(
                        color: StatusColors.of(context).onTrack.soft,
                        border: Border.all(color: StatusColors.of(context).onTrack.strong),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
              subtitle: Text(
                switch (target) {
                  null when growing => "Pour plus tard, une fois adulte.",
                  null => 'Ajoute la fourchette conseillée par ton véto.',
                  final target when growing => "${unit.rangeLabel(target)}, à l'âge adulte",
                  final target => unit.rangeLabel(target),
                },
              ),
              onTap: () => showFormSheet(
                context,
                TargetWeightForm(petId: widget.petId, unit: unit, existing: target),
              ),
            ),
            if (pet != null && hasBodyShape(pet)) ...[
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                title: const Text('Silhouette'),
                subtitle: Text(
                  switch (pet.bodyCheck) {
                    null => 'Trop maigre, bien, trop rond ? Vérifie avec tes mains.',
                    final check => checkLabel(check),
                  },
                ),
                onTap: () => showFormSheet(context, BodyShapeForm(pet: pet)),
              ),
            ],
            const Divider(indent: 16, endIndent: 16),
            ListTile(
              title: const Text('Rappel de pesée'),
              subtitle: Text(
                switch (pet?.weighing) {
                  null => 'Pour ne pas oublier de le peser.',
                  final plan =>
                    '${plan.every.label}, prochaine fois le '
                        '${shortDate(nextWeighing(plan, last: last.recordedAt))}',
                },
              ),
              onTap: pet == null
                  ? null
                  : () => showFormSheet(
                      context,
                      WeighingForm(pet: pet, lastWeighing: last.recordedAt),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

/// How many days there are from the first to the last of [entries].
int _days(List<WeightEntry> entries) => entries.isEmpty
    ? 0
    : daysUntil(entries.first.recordedAt, now: entries.last.recordedAt);

class _WeightChart extends StatelessWidget {
  const _WeightChart({required this.entries, required this.target, required this.unit});

  /// Most recent first, over several days.
  final List<WeightEntry> entries;
  final WeightRange? target;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Drawn in the pet's unit, for the labels on the left to fall on round values of it.
    final target = switch (this.target) {
      (:final min, :final max) => (min: unit.from(min), max: unit.from(max)),
      null => null,
    };
    final first = entries.last;
    final spots = [
      for (final entry in entries.reversed)
        FlSpot(
          daysUntil(entry.recordedAt, now: first.recordedAt).toDouble(),
          unit.from(entry.weightKg),
        ),
    ];
    // Tall enough to hold the target too, or the curve would say nothing of how
    // far it is.
    final heights = [for (final spot in spots) spot.y, ?target?.min, ?target?.max];
    final lowest = heights.reduce(min);
    final highest = heights.reduce(max);
    final margin = max((highest - lowest) * 0.12, highest * 0.01);

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        children: [
          SizedBox(
            height: 180,
            child: LineChart(
              LineChartData(
                minY: lowest - margin,
                maxY: highest + margin,
                rangeAnnotations: RangeAnnotations(
                  horizontalRangeAnnotations: [
                    if (target != null)
                      HorizontalRangeAnnotation(
                        y1: target.min,
                        y2: target.max,
                        color: StatusColors.of(context).onTrack.soft,
                      ),
                  ],
                ),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: theme.colorScheme.outlineVariant, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => theme.colorScheme.inverseSurface,
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItems: (touched) => [
                      for (final spot in touched)
                        LineTooltipItem(
                          '${decimal(spot.y)} ${unit.symbol}\n'
                          '${shortDate(entries[entries.length - 1 - spot.spotIndex].recordedAt)}',
                          theme.textTheme.labelMedium!.copyWith(
                            color: theme.colorScheme.onInverseSurface,
                          ),
                        ),
                    ],
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  bottomTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      // The top and bottom of the chart rarely fall on a round
                      // value, and their labels would overlap the regular ones.
                      minIncluded: false,
                      maxIncluded: false,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(
                          meta.formattedValue.replaceAll('.', ','),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    // Without this the curve dips below or above the real weights.
                    preventCurveOverShooting: true,
                    color: theme.colorScheme.primary,
                    barWidth: 3,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 44),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final entry in [first, entries.first])
                  Flexible(
                    child: Text(shortDate(entry.recordedAt), style: theme.textTheme.bodySmall),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
