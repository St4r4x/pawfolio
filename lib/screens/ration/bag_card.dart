import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../food_bags.dart';
import '../../formatting.dart';
import '../../models/pet.dart';
import '../../providers/clock_provider.dart';
import '../../providers/food_bags_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/record_tile.dart';
import 'bag_form.dart';

/// How long the bag that [pet] eats from will last, or the way to know. Only for one that eats
/// dry food: a tin says by itself how many are left.
class BagCard extends ConsumerWidget {
  const BagCard(this.pet, {super.key});

  final Pet pet;

  /// Lined up with what is above.
  static final _inLine = TextButton.styleFrom(padding: const EdgeInsets.only(right: 12));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supplies = ref.watch(foodSuppliesProvider).value;
    // Not known yet, or not without a connection.
    if (supplies == null) return const SizedBox.shrink();
    final supply = supplies.where((it) => it.bag.feeds(pet.id)).firstOrNull;
    final colors = Theme.of(context).colorScheme;
    if (supply == null) {
      return TileCard(
        tiles: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: colors.surfaceContainerHighest,
              foregroundColor: colors.onSurface,
              child: const Icon(Icons.inventory_2_outlined, size: 22),
            ),
            title: const Text('Suivre son sac de croquettes'),
            subtitle: const Text('Combien de jours il dure, et quand en racheter'),
            trailing: Icon(Icons.chevron_right, size: 20, color: colors.onSurfaceVariant),
            onTap: () => showFormSheet(context, BagForm(petId: pet.id)),
          ),
        ],
      );
    }
    final now = ref.watch(clockProvider)();
    final text = Theme.of(context).textTheme;
    final left = supply.leftGrams(now: now);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              supply.eaters.length > 1 ? 'Le sac de ${supply.names}' : 'Son sac de croquettes',
              style: text.bodySmall,
            ),
            const SizedBox(height: 2),
            Text(supply.leftLabel(now: now), style: text.titleLarge),
            const SizedBox(height: 12),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: min(1, left / supply.bag.bagGrams),
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
                backgroundColor: colors.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 12),
            Text(switch (supply.emptyOn) {
              _ when left < supply.gramsPerDay =>
                'Tu en as racheté ? Dis-le ici, et le compte repart.',
              final emptyOn? =>
                'Jusque vers le ${dayMonth(emptyOn)} : environ ${foodLabel(left)}, '
                    'à ${supply.gramsPerDay}\u00a0g par jour.',
              null => 'Environ ${foodLabel(left)}.',
            }),
            const SizedBox(height: 4),
            Wrap(
              spacing: 12,
              children: [
                TextButton.icon(
                  style: _inLine,
                  onPressed: () => showFormSheet(context, BagBoughtForm(supply)),
                  icon: const Icon(Icons.check, size: 20),
                  label: const Text('Racheté'),
                ),
                TextButton.icon(
                  style: _inLine,
                  onPressed: () =>
                      showFormSheet(context, BagForm(petId: supply.bag.petId, existing: supply)),
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  label: const Text('Corriger'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
