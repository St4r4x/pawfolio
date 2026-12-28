import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/emergency_numbers.dart';
import '../../providers/clock_provider.dart';
import '../../widgets/foods_tile.dart';
import 'widgets/contact_card.dart';

/// What to do, and whom to call, when a pet swallowed something it shouldn't have.
class PoisonScreen extends ConsumerWidget {
  const PoisonScreen({this.foodsPath = '/aliments', super.key});

  /// The page about what pets may eat.
  final String foodsPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = poisonCentersAnswer(ref.watch(clockProvider)());
    final small = Theme.of(context).textTheme.bodySmall;
    return Scaffold(
      appBar: AppBar(title: const Text('Il a avalé quelque chose')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          const Text(
            'Ne le fais pas vomir. Ne lui donne ni lait, ni médicament. Garde l\'emballage, ou un '
            'morceau de la plante.',
          ),
          const SizedBox(height: 16),
          if (!open) ...[
            ContactCard(
              name: onCallVets.name,
              details: [
                "Les centres antipoison répondent à partir de 8 h 30. D'ici là, appelle le véto de "
                    'garde.',
                ...onCallVets.details,
              ],
              phone: onCallVets.phone,
              first: true,
            ),
            const SizedBox(height: 12),
          ],
          for (final (index, (:name, :fullName, :phone)) in poisonCenters.indexed) ...[
            ContactCard(
              name: name,
              details: [fullName, 'Tous les jours, de 8 h 30 à minuit'],
              phone: phone,
              // Either will do: one of them has to be the one to press.
              first: open && index == 0,
            ),
            const SizedBox(height: 12),
          ],
          Text("Dis ce qu'il a avalé, combien, et vers quelle heure.", style: small),
          const SizedBox(height: 20),
          FoodsTile(path: foodsPath),
          const SizedBox(height: 20),
          const EmergencyNumbersNote(),
        ],
      ),
    );
  }
}

/// How far the numbers can be trusted.
class EmergencyNumbersNote extends StatelessWidget {
  const EmergencyNumbersNote({super.key});

  @override
  Widget build(BuildContext context) => Text(
    'Numéros pour la France, vérifiés en $emergencyNumbersCheckedOn.',
    style: Theme.of(context).textTheme.bodySmall,
    textAlign: TextAlign.center,
  );
}
