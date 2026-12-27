import 'package:flutter/material.dart';

import '../../../data/breed_predispositions.dart';
import '../../../widgets/record_tile.dart';

const _disclaimer =
    'Informations générales sur la race, à titre indicatif — '
    'ne remplacent pas l\'avis d\'un vétérinaire.';

/// Opens the health predispositions of [breed]. Shows nothing for a breed
/// without any on record.
class BreedPredispositionsButton extends StatelessWidget {
  const BreedPredispositionsButton({required this.breed, super.key});

  final String breed;

  /// Whether there is something to show about [breed].
  static bool isUseful(String breed) => predispositionsForBreed(breed).isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final predispositions = predispositionsForBreed(breed);
    if (predispositions.isEmpty) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.info_outline, size: 20),
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      tooltip: 'Prédispositions de la race',
      onPressed: () => _open(context, predispositions),
    );
  }

  void _open(BuildContext context, List<BreedPredisposition> predispositions) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(breed, style: Theme.of(sheetContext).textTheme.titleLarge),
            ),
            for (final predisposition in predispositions)
              RecordTile(
                icon: Icons.health_and_safety_outlined,
                title: predisposition.condition,
                details: [predisposition.note],
              ),
            const Divider(indent: 16, endIndent: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text(_disclaimer, style: Theme.of(sheetContext).textTheme.bodySmall),
            ),
          ],
        ),
      ),
    );
  }
}
