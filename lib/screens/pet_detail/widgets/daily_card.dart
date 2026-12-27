import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../feeding.dart';
import '../../../formatting.dart';
import '../../../heats.dart';
import '../../../models/care_routine.dart';
import '../../../models/journal_entry.dart';
import '../../../models/moment.dart';
import '../../../models/pet.dart';
import '../../../moments.dart';
import '../../../providers/clock_provider.dart';
import '../../../providers/household_provider.dart';
import '../../../providers/moments_provider.dart';
import '../../../providers/pet_records_provider.dart';
import '../../../widgets/large_text.dart';
import '../../../widgets/record_icons.dart';
import '../../../widgets/record_tile.dart';
import '../../../widgets/section_title.dart';
import '../../moments/moments_screen.dart';

/// What comes back day after day, and the last thing each says.
class DailyCard extends ConsumerWidget {
  const DailyCard({required this.pet, required this.records, super.key});

  final Pet pet;
  final PetRecords records;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final tiles = [
      if (!pet.isInMemory)
        _DailyTile(
          icon: momentIcon(MomentKind.meal),
          title: momentsTitle(pet.species),
          last: switch ((ref.watch(momentsProvider).value ?? const <Moment>[])
              .of(pet.id)
              .latest(MomentKind.meal)) {
            final meal? => momentLabel(meal, ref.watch(householdNamesProvider), now: now),
            null => null,
          },
          path: '/pets/${pet.id}/repas',
        ),
      if (canBeFed(pet))
        _DailyTile(
          icon: Icons.scale_outlined,
          title: 'Ration',
          last: _ration(now),
          path: '/pets/${pet.id}/ration',
        ),
      if (!pet.isInMemory)
        _DailyTile(
          icon: Icons.spa_outlined,
          title: 'Soins courants',
          last: switch (records.routines.firstOrNull) {
            CareRoutine(:final label, :final nextOn) => '$label, ${switch (daysUntil(nextOn, now: now)) {
              < 0 => "aujourd'hui",
              _ => fromNowLabel(nextOn, now: now),
            }}',
            null => null,
          },
          path: '/pets/${pet.id}/soins',
        ),
      // Nothing is left to note about a pet that died.
      if (!pet.isInMemory || records.journal.isNotEmpty)
        _DailyTile(
          icon: Icons.edit_note,
          title: 'Journal',
          last: switch (records.journal.firstOrNull) {
            JournalEntry(:final symptom, :final date) =>
              '${symptom.label}, ${pastDayLabel(date, now: now)}',
            null => null,
          },
          path: '/pets/${pet.id}/journal',
        ),
      // Kept once she is neutered: those before still say something.
      if (records.heats.isNotEmpty || (!pet.isInMemory && canBeInHeat(pet)))
        _DailyTile(
          icon: Icons.female,
          title: 'Chaleurs',
          last: _heats(now),
          path: '/pets/${pet.id}/chaleurs',
        ),
    ];
    return tiles.isEmpty
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(pet.isInMemory ? 'Dans son carnet' : 'Au quotidien'),
              TileCard(tiles: tiles),
            ],
          );
  }

  String? _ration(DateTime now) => switch ((records.ration, records.weights.firstOrNull)) {
    (final ration?, final weight?) => switch (DailyRation.of(
      pet,
      ration,
      weight.weightKg,
      now: now,
    )) {
      final daily? => '${daily.amountLabel} par jour',
      null => 'À voir avec ton véto',
    },
    _ => null,
  };

  String? _heats(DateTime now) {
    final last = records.heats.firstOrNull;
    if (last == null) return null;
    if (pet.isInMemory || !canBeInHeat(pet)) return 'Dernières le ${shortDate(last.startedOn)}';
    if (last.isUnderWay(now: now)) return 'En cours, depuis le ${dayMonth(last.startedOn)}';
    return switch (pet.species == 'dog' ? nextHeat(records.heats, now: now) : null) {
      final next? => 'Attendues ${aroundLabel(next.around, now: now)}',
      null => 'Dernières le ${shortDate(last.startedOn)}',
    };
  }
}

class _DailyTile extends StatelessWidget {
  const _DailyTile({
    required this.icon,
    required this.title,
    required this.last,
    required this.path,
  });

  final IconData icon;
  final String title;

  /// Null when nothing was noted yet.
  final String? last;
  final String path;

  @override
  Widget build(BuildContext context) {
    final Color muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final last = switch (this.last) {
      final last? => Text(
        last,
        style: Theme.of(context).textTheme.bodySmall,
        textAlign: usesLargeText(context) ? TextAlign.start : TextAlign.end,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      null => null,
    };
    return ListTile(
      minTileHeight: 52,
      contentPadding: const EdgeInsets.fromLTRB(16, 0, 12, 0),
      leading: Icon(icon),
      title: last == null || usesLargeText(context)
          ? Text(title)
          : Row(
              spacing: 12,
              children: [Text(title), Expanded(child: last)],
            ),
      subtitle: usesLargeText(context) ? last : null,
      trailing: Icon(Icons.chevron_right, size: 20, color: muted),
      onTap: () => context.push(path),
    );
  }
}
