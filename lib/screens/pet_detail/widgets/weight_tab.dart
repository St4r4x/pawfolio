import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../formatting.dart';
import '../../../models/weight_entry.dart';
import '../../../providers/weight_entries_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/async_body.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/record_tile.dart';
import 'weight_form.dart';

class WeightTab extends ConsumerWidget {
  const WeightTab({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: AsyncBody(
        value: ref.watch(weightEntriesProvider(petId)),
        onRetry: () => ref.invalidate(weightEntriesProvider(petId)),
        empty: const EmptyState(
          illustration: LineIllustration('no_weight_entries'),
          title: 'Aucune pesée enregistrée',
          subtitle: 'Ajoute la première pesée avec le bouton + ci-dessous.',
        ),
        builder: (entries) => RecordList(
          header: entries.length < 2 ? null : _WeightChart(entries: entries),
          tiles: [
            for (final entry in entries)
              RecordTile(
                icon: Icons.monitor_weight_outlined,
                title: weightLabel(entry.weightKg),
                details: [shortDate(entry.recordedAt)],
                onEdit: () => showFormSheet(context, WeightForm(petId: petId, existing: entry)),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Ajouter',
        onPressed: () => showFormSheet(context, WeightForm(petId: petId)),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _WeightChart extends StatelessWidget {
  const _WeightChart({required this.entries});

  final List<WeightEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chronological = entries.reversed.toList();
    // num.clamp returns num, not double — SideTitles.interval needs an explicit toDouble().
    final labelInterval = (chronological.length / 4)
        .ceil()
        .clamp(1, chronological.length)
        .toDouble();

    return Container(
      height: 200,
      margin: const EdgeInsets.only(bottom: 20),
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: theme.colorScheme.outlineVariant, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => theme.colorScheme.inverseSurface,
              getTooltipItems: (spots) => [
                for (final spot in spots)
                  LineTooltipItem(
                    weightLabel(spot.y),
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
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                // The lowest and highest weights rarely fall on a round value,
                // and their labels would overlap the regular ones.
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
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: labelInterval,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= chronological.length) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    meta: meta,
                    // Keeps the first and last dates inside the chart.
                    fitInside: SideTitleFitInsideData.fromTitleMeta(meta, distanceFromEdge: 0),
                    child: Text(
                      dayMonth(chronological[index].recordedAt),
                      style: theme.textTheme.bodySmall,
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (final (index, entry) in chronological.indexed)
                  FlSpot(index.toDouble(), entry.weightKg),
              ],
              isCurved: true,
              // Without this the curve dips below or above the real weights.
              preventCurveOverShooting: true,
              color: theme.colorScheme.primary,
              barWidth: 3,
            ),
          ],
        ),
      ),
    );
  }
}
