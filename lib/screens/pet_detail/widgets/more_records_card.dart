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
import '../../../spending.dart';
import '../../../widgets/record_icons.dart';
import '../../../widgets/record_tile.dart';
import '../../moments/moments_screen.dart';

/// The way to the records that aren't on a tile above, and the last thing each says.
class MoreRecordsCard extends ConsumerWidget {
  const MoreRecordsCard({required this.pet, required this.records, super.key});

  final Pet pet;
  final PetRecords records;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final spending = spendingOf(records, now: now);
    final tiles = [
      // Nothing is left to note about a pet that died.
      if (!pet.isInMemory || records.journal.isNotEmpty)
        _RecordsTile(
          icon: Icons.edit_note,
          title: 'Journal',
          subtitle: switch (records.journal.firstOrNull) {
            JournalEntry(:final symptom, :final date) =>
              '${symptom.label}, ${pastDayLabel(date, now: now)}',
            null => 'Symptômes et observations, pour ton véto',
          },
          path: '/pets/${pet.id}/journal',
        ),
      if (!pet.isInMemory) ...[
        _RecordsTile(
          icon: Icons.spa_outlined,
          title: 'Soins courants',
          subtitle: switch (records.routines.firstOrNull) {
            CareRoutine(:final label, :final nextOn) => '$label, ${switch (daysUntil(nextOn, now: now)) {
              < 0 => "aujourd'hui",
              _ => fromNowLabel(nextOn, now: now),
            }}',
            null => 'Griffes, brossage, litière…',
          },
          path: '/pets/${pet.id}/soins',
        ),
        _RecordsTile(
          icon: momentIcon(MomentKind.meal),
          title: momentsTitle(pet.species),
          subtitle: switch ((ref.watch(momentsProvider).value ?? const <Moment>[])
              .of(pet.id)
              .latest(MomentKind.meal)) {
            final meal? => 'Repas ${momentLabel(meal, ref.watch(householdNamesProvider), now: now)}',
            null => 'À quelle heure, et par qui',
          },
          path: '/pets/${pet.id}/repas',
        ),
      ],
      if (canBeFed(pet))
        _RecordsTile(
          icon: Icons.scale_outlined,
          title: 'Ration',
          subtitle: _ration(now),
          path: '/pets/${pet.id}/ration',
        ),
      // Kept once she is neutered: those before still say something.
      if (records.heats.isNotEmpty || (!pet.isInMemory && canBeInHeat(pet)))
        _RecordsTile(
          icon: Icons.female,
          title: 'Chaleurs',
          subtitle: _heats(now),
          path: '/pets/${pet.id}/chaleurs',
        ),
      if (!pet.isInMemory || spending.isNotEmpty)
        _RecordsTile(
          icon: Icons.savings_outlined,
          title: 'Dépenses',
          subtitle: switch (spending.firstOrNull?.date.year) {
            final year? =>
              '${priceLabel(totalOf([for (final it in spending) if (it.date.year == year) it.price]))} '
                  'en $year',
            null => 'Croquettes, véto, assurance…',
          },
          path: '/pets/${pet.id}/depenses',
        ),
    ];
    return tiles.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TileCard(tiles: tiles),
          );
  }

  String _ration(DateTime now) => switch ((records.ration, records.weights.firstOrNull)) {
    (final ration?, final weight?) => switch (DailyRation.of(
      pet,
      ration,
      weight.weightKg,
      now: now,
    )) {
      final daily? => '${daily.amountLabel} par jour',
      null => 'À voir avec ton véto',
    },
    _ => 'Combien lui donner chaque jour',
  };

  String _heats(DateTime now) {
    final last = records.heats.firstOrNull;
    if (last == null) return 'Dates et prochaine période';
    if (pet.isInMemory || !canBeInHeat(pet)) return 'Dernières le ${shortDate(last.startedOn)}';
    if (last.isUnderWay(now: now)) return 'En cours, depuis le ${dayMonth(last.startedOn)}';
    return switch (pet.species == 'dog' ? nextHeat(records.heats, now: now) : null) {
      final next? => 'Attendues ${aroundLabel(next.around, now: now)}',
      null => 'Dernières le ${shortDate(last.startedOn)}',
    };
  }
}

class _RecordsTile extends StatelessWidget {
  const _RecordsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.path,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String path;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: colors.surfaceContainerHighest,
        foregroundColor: colors.onSurface,
        child: Icon(icon, size: 22),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Icon(Icons.chevron_right, size: 20, color: colors.onSurfaceVariant),
      onTap: () => context.push(path),
    );
  }
}
