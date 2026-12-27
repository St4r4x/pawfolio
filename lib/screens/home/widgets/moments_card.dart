import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../models/moment.dart';
import '../../../models/pet.dart';
import '../../../moments.dart';
import '../../../providers/clock_provider.dart';
import '../../../providers/household_provider.dart';
import '../../../providers/moments_provider.dart';
import '../../../widgets/pet_avatar.dart';
import '../../../widgets/record_icons.dart';
import '../../../widgets/record_tile.dart';
import '../../moments/moment_actions.dart';

/// Whether each of [pets] has eaten, and one tap to say so. Nothing until the household has
/// noted a meal or a walk, and nothing again once it no longer does.
class MomentsCard extends ConsumerWidget {
  const MomentsCard(this.pets, {this.margin = EdgeInsets.zero, super.key});

  final List<Pet> pets;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Out of reach, it is one card less.
    final moments = ref.watch(momentsProvider).value ?? const <Moment>[];
    final followed = [
      for (final pet in pets)
        if (moments.of(pet.id) case final its when its.isNotEmpty) (pet: pet, moments: its),
    ];
    if (followed.isEmpty) return const SizedBox.shrink();
    final names = ref.watch(householdNamesProvider);
    final now = ref.watch(clockProvider)();
    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              followed.any((it) => MomentKind.of(it.pet.species).length > 1)
                  ? 'Repas et sorties'
                  : 'Repas',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 12),
          TileCard(
            tiles: [
              for (final (:pet, :moments) in followed)
                _PetTile(pet, moments: moments, names: names, now: now),
            ],
          ),
        ],
      ),
    );
  }
}

class _PetTile extends StatelessWidget {
  const _PetTile(this.pet, {required this.moments, required this.names, required this.now});

  final Pet pet;
  final List<Moment> moments;
  final Map<String, String> names;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final lines = [
      for (final kind in MomentKind.of(pet.species))
        if (moments.latest(kind) case final latest?)
          '${kind.label} ${momentLabel(latest, names, now: now)}'
        // A dog whose walks nobody notes: that says nothing.
        else if (kind == MomentKind.meal)
          'Pas de repas noté',
    ];
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      leading: PetAvatar(species: pet.species, radius: 20, photoUrl: pet.photoUrl),
      title: Text(pet.name),
      subtitle: Text(lines.join('\n')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final kind in MomentKind.of(pet.species))
            IconButton(
              onPressed: () => noteMoment(context, pet, kind),
              icon: Icon(momentIcon(kind)),
              color: Theme.of(context).colorScheme.primary,
              tooltip: switch (kind) {
                MomentKind.meal => 'Noter un repas de ${pet.name}',
                MomentKind.walk => 'Noter une sortie de ${pet.name}',
              },
            ),
        ],
      ),
      onTap: () => context.push('/pets/${pet.id}/repas'),
    );
  }
}
