import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../doses.dart';
import '../../../body_shape.dart';
import '../../../formatting.dart';
import '../../../models/pet.dart';
import '../../../models/weight_entry.dart';
import '../../../providers/pet_records_provider.dart';
import '../../../reminders.dart';
import '../../../weights.dart';
import '../../../widgets/large_text.dart';
import '../../../widgets/skeleton.dart';
import '../../../widgets/status_pill.dart';

/// Where a pet's health stands: one tile per kind of record, each opening the
/// full list.
class PetTiles extends StatelessWidget {
  const PetTiles({required this.pet, required this.records, super.key});

  final Pet pet;
  final PetRecords records;

  /// Nothing is left to fill in for a pet that died.
  Widget get _nothingYet => _Footnote(pet.isInMemory ? '' : 'À compléter');

  /// The most pressing reminder of one kind, or else the last record.
  (String, Widget) _summary(ReminderSource source, (String, String)? last) {
    final next = records.reminders.where((item) => item.source == source).firstOrNull;
    if (next != null) {
      return (next.label, StatusPill(urgency: next.status, label: shortDueLabel(next)));
    }
    if (last == null) return ('Aucun', _nothingYet);
    return (last.$1, _Footnote(last.$2));
  }

  @override
  Widget build(BuildContext context) {
    final petId = pet.id;
    final unit = WeightUnit.of(pet.species);
    final PetRecords(:vaccinations, :treatments, :vetVisits, :weights) = records;
    final (vaccination, vaccinationStatus) = _summary(ReminderSource.vaccination, switch (vaccinations.firstOrNull) {
      final last? => (last.name, 'Fait le ${shortDate(last.dateAdministered)}'),
      null => null,
    });
    final (treatment, treatmentStatus) = _summary(ReminderSource.treatment, switch (treatments.firstOrNull) {
      final last? when last.isCourse => (last.name, capitalized(last.periodLabel)),
      final last? => (last.name, 'Donné le ${shortDate(last.dateGiven)}'),
      null => null,
    });
    final (visit, visitStatus) = _summary(ReminderSource.vetVisit, switch (vetVisits.firstOrNull) {
      final last? => (last.reason, 'Le ${shortDate(last.visitDate)}'),
      null => null,
    });

    final weighing = records.reminders
        .where(
          (item) =>
              item.source == ReminderSource.weighing && item.urgency != ReminderUrgency.later,
        )
        .firstOrNull;

    final tooThinOrRound = switch (pet.bodyCheck?.shape) {
      BodyShape.ideal => null,
      final shape => shape,
    };

    return _TileGrid(
      tiles: [
        _Tile(
          icon: Icons.vaccines_outlined,
          label: 'Vaccins',
          value: vaccination,
          footer: vaccinationStatus,
          onTap: () => context.push('/pets/$petId/vaccins'),
        ),
        _Tile(
          icon: Icons.medication_outlined,
          label: 'Traitements',
          value: treatment,
          footer: treatmentStatus,
          onTap: () => context.push('/pets/$petId/traitements'),
        ),
        _Tile(
          icon: Icons.medical_services_outlined,
          label: 'Rendez-vous',
          value: visit,
          footer: visitStatus,
          onTap: () => context.push('/pets/$petId/rendez-vous'),
        ),
        _Tile(
          icon: Icons.monitor_weight_outlined,
          label: 'Poids',
          value: weights.isEmpty ? 'Aucun' : unit.label(weights.first.weightKg),
          footer: switch ((weights, pet.isGrowing ? null : pet.targetWeight)) {
            // An old weight says little: a new one comes first.
            _ when weighing != null => StatusPill(
              urgency: weighing.status,
              label: shortDueLabel(weighing),
            ),
            (_, null) when tooThinOrRound != null => StatusPill(
              urgency: ReminderUrgency.soon,
              label: tooThinOrRound.label,
            ),
            ([], _) => _nothingYet,
            ([final last, ...], final target?) => switch (targetStatus(last.weightKg, target, unit: unit)) {
              (:final urgency, :final label) => StatusPill(urgency: urgency, label: label),
            },
            ([final only], null) => _Footnote('Le ${shortDate(only.recordedAt)}'),
            ([final last, final previous, ...], null) => _Footnote(
              weightChangeLabel(
                last,
                (pet.isGrowing ? aMonthBefore(weights) : null) ?? previous,
                unit: unit,
              ),
            ),
          },
          chart: weights.length < 2 ? null : _Sparkline(weights.take(6).toList().reversed.toList()),
          onTap: () => context.push('/pets/$petId/poids'),
        ),
      ],
    );
  }
}

/// The page's outline while its records load.
class PetTilesSkeleton extends StatelessWidget {
  const PetTilesSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Skeleton(
    child: _TileGrid(
      tiles: [
        for (var i = 0; i < 4; i++)
          const Card(
            child: Padding(
              padding: EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 80, height: 18),
                  SizedBox(height: 10),
                  SkeletonBox(width: 100),
                  SizedBox(height: 10),
                  SkeletonBox(width: 80, height: 24, radius: 12),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// Two tiles side by side, or one under the other when text is enlarged. Tiles
/// of a same row share the height of the tallest.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    if (usesLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: tiles,
      );
    }
    return Column(
      spacing: 12,
      children: [
        for (var i = 0; i < tiles.length; i += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Expanded(child: tiles[i]),
                Expanded(child: tiles[i + 1]),
              ],
            ),
          ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.label,
    required this.value,
    required this.footer,
    required this.onTap,
    this.chart,
  });

  final IconData icon;
  final String label;
  final String value;
  final Widget footer;
  final Widget? chart;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                spacing: 8,
                children: [
                  Icon(icon, size: 20),
                  Expanded(
                    child: Text(
                      label,
                      style: text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ?chart,
                ],
              ),
              const SizedBox(height: 6),
              Text(value, style: text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 6),
              // On the narrowest phones, a status shrinks a little rather than
              // lose its last letters.
              FittedBox(fit: BoxFit.scaleDown, child: footer),
            ],
          ),
        ),
      ),
    );
  }
}

class _Footnote extends StatelessWidget {
  const _Footnote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    // As tall as a status pill, so that tiles line up.
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(text, maxLines: 1, style: Theme.of(context).textTheme.bodySmall),
  );
}

/// The shape of the last weights, without a scale: the full chart is one tap
/// away.
class _Sparkline extends StatelessWidget {
  const _Sparkline(this.weights);

  final List<WeightEntry> weights;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(
      size: const Size(52, 20),
      painter: _SparklinePainter(
        [for (final entry in weights) entry.weightKg],
        line: colors.onSurfaceVariant,
        dot: colors.onSurface,
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter(this.values, {required this.line, required this.dot});

  final List<double> values;
  final Color line;
  final Color dot;

  @override
  void paint(Canvas canvas, Size size) {
    const margin = 5.0;
    final lowest = values.reduce(min);
    final range = values.reduce(max) - lowest;
    final points = [
      for (final (index, value) in values.indexed)
        Offset(
          margin + index / (values.length - 1) * (size.width - 2 * margin),
          range == 0
              ? size.height / 2
              : size.height - margin - (value - lowest) / range * (size.height - 2 * margin),
        ),
    ];
    canvas
      ..drawPath(
        Path()..addPolygon(points, false),
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawCircle(points.last, 4, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.values != values || old.line != line || old.dot != dot;
}
