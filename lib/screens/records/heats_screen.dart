import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../error_message.dart';
import '../../formatting.dart';
import '../../heats.dart';
import '../../models/heat.dart';
import '../../models/pet.dart';
import '../../providers/clock_provider.dart';
import '../../providers/heats_provider.dart';
import '../../providers/pets_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/record_tile.dart';
import 'heat_form.dart';
import 'record_gestures.dart';
import 'records_scaffold.dart';

/// When a female was in heat, what to watch for, and for a dog, when the next one is due.
class HeatsScreen extends ConsumerWidget {
  const HeatsScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(petsProvider).value?.where((pet) => pet.id == petId).firstOrNull;
    return RecordsScaffold(
      title: 'Chaleurs',
      petId: petId,
      onAdd: () => showFormSheet(context, HeatForm(petId: petId)),
      body: AsyncBody(
        value: ref.watch(heatsProvider(petId)),
        onRetry: () => ref.invalidate(heatsProvider(petId)),
        empty: EmptyState(
          illustration: const Icon(Icons.female, size: 64),
          title: 'Rien de noté',
          subtitle: pet?.species == 'cat'
              ? 'Note le premier jour de ses chaleurs, pour en parler à ton véto.'
              : 'Note le premier jour de ses chaleurs : Pawfolio te dira vers quand attendre les '
                    'prochaines.',
        ),
        builder: (heats) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Nothing is left to expect once she is neutered, or gone.
            if (pet != null && !pet.isInMemory && canBeInHeat(pet)) ...[
              _Now(pet, heats),
              const SizedBox(height: 24),
            ],
            TileCard(
              tiles: [
                for (final heat in heats)
                  RecordGestures(
                    heat,
                    child: RecordTile(
                      icon: Icons.female,
                      title: capitalized(heat.periodLabel(now: ref.watch(clockProvider)())),
                      details: [?heat.lengthLabel, ?heat.notes],
                      maxLines: null,
                      onEdit: () => editRecord(context, heat),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Where she stands: in heat, just out of it, or waiting for the next.
class _Now extends ConsumerStatefulWidget {
  const _Now(this.pet, this.heats);

  final Pet pet;

  /// The most recent first, at least one.
  final List<Heat> heats;

  @override
  ConsumerState<_Now> createState() => _NowState();
}

class _NowState extends ConsumerState<_Now> {
  bool _saving = false;

  Future<void> _end(Heat heat, DateTime day) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _saving = true);
    try {
      await container
          .read(heatsRepositoryProvider)
          .update(
            Heat(
              id: heat.id,
              petId: heat.petId,
              startedOn: heat.startedOn,
              endedOn: day,
              notes: heat.notes,
            ),
          );
      container.invalidate(heatsProvider(heat.petId));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final heats = widget.heats;
    final last = heats.first;
    final isDog = widget.pet.species == 'dog';
    final underWay = last.isUnderWay(now: now);
    final next = isDog ? nextHeat(heats, now: now) : null;
    final isLate = next != null && _isBeforeThisMonth(next.around, now);

    final (title, advice) = switch (next) {
      _ when underWay => (
        switch (-daysUntil(last.startedOn, now: now)) {
          0 => "En chaleurs depuis aujourd'hui",
          1 => 'En chaleurs depuis hier',
          final days => 'En chaleurs depuis $days jours',
        },
        isDog
            ? 'Elles durent le plus souvent 2 à 3 semaines. Garde-la en laisse et loin des mâles '
                  "jusqu'au bout : elle peut être fécondée même quand les pertes s'éclaircissent."
            : 'Garde-la à la maison : elle cherchera à sortir, et peut être fécondée dès les '
                  'premiers jours.',
      ),
      (:final around, :final gap, :final from) => (
        '${isLate ? 'Attendues' : 'Prochaines'} ${aroundLabel(around, now: now)}',
        [
          if (isLate)
            'Certaines chaleurs passent presque inaperçues. Si tu n\'as rien vu, parles-en à ton '
                'véto.'
          else if (from > 0)
            'Les siennes reviennent tous les ${gapLabel(gap)} environ.'
          else
            "C'est une moyenne : tous les 7 mois environ, de 4 mois à plus d'un an selon les "
                'chiennes. Avec les prochaines, la date sera plus juste.',
        ].join(' '),
      ),
      null when isDog => (
        'Dernières le ${shortDate(last.startedOn)}',
        "S'il y en a eu d'autres depuis, ajoute-les : Pawfolio te dira vers quand attendre les "
            'prochaines.',
      ),
      null => (
        'Dernières le ${shortDate(last.startedOn)}',
        "Du printemps au début de l'automne surtout, une chatte est de nouveau en chaleurs toutes "
            "les 2 à 3 semaines, tant qu'elle n'est ni pleine ni stérilisée.",
      ),
    };
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text(title, style: text.titleLarge),
                Text(advice),
                if (underWay)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: FilledButton.tonal(
                      onPressed: _saving ? null : () => _end(last, now),
                      child: const Text("C'est fini"),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (last.isRecent(now: now)) const _Watch(),
      ],
    );
  }

  static bool _isBeforeThisMonth(DateTime date, DateTime now) =>
      date.isBefore(DateTime(now.year, now.month));
}

/// The weeks after are when a womb gets infected, which kills in a few days.
class _Watch extends StatelessWidget {
  const _Watch();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('À surveiller pendant deux mois', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          const Text(
            'Si elle boit beaucoup, reste abattue, vomit, a le ventre gonflé ou des pertes, appelle '
            "ton véto tout de suite : l'utérus peut s'infecter après des chaleurs, et c'est une "
            'urgence.',
          ),
          TextButton.icon(
            style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)),
            onPressed: () => context.push('/urgence'),
            icon: const Icon(Icons.emergency_outlined, size: 20),
            label: const Text('Urgence'),
          ),
        ],
      ),
    ),
  );
}
