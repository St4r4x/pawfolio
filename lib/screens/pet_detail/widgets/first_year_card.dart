import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../first_year.dart';
import '../../../models/pet.dart';
import '../../../providers/clock_provider.dart';
import '../../../providers/pet_records_provider.dart';
import '../../../widgets/line_end.dart';
import '../../../widgets/record_tile.dart';

/// The way to all there is to do in the first year of a puppy or a kitten, and the next of it.
class FirstYearCard extends ConsumerWidget {
  const FirstYearCard({required this.pet, required this.records, super.key});

  final Pet pet;
  final PetRecords records;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = nextMilestone(
      firstYearOf(
        pet,
        vaccinations: records.vaccinations,
        treatments: records.treatments,
        vetVisits: records.vetVisits,
        now: ref.watch(clockProvider)(),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TileCard(
        tiles: [
          ListTile(
            leading: const Icon(Icons.timeline),
            title: const Text('Sa première année'),
            subtitle: next == null ? null : Text(next.summary),
            trailing: const LineEnd.page(),
            onTap: () => context.push('/pets/${pet.id}/premiere-annee'),
          ),
        ],
      ),
    );
  }
}
