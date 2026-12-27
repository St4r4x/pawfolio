import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../emergency.dart';
import '../../lost_pet.dart';
import '../../models/favorite_vet.dart';
import '../../models/pet.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/pets_provider.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/line_end.dart';
import '../../widgets/record_tile.dart';
import '../../widgets/section_title.dart';
import 'poison_screen.dart';
import 'widgets/first_call_card.dart';
import 'widgets/pet_facts.dart';

/// Whom to call when a pet is in danger, and what to tell them. One number stands out, and
/// what is only needed at times is one tap away. Everything but the clinics around is there
/// without a connection.
class EmergencyScreen extends ConsumerStatefulWidget {
  const EmergencyScreen({super.key});

  @override
  ConsumerState<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends ConsumerState<EmergencyScreen> {
  String? _petId;

  @override
  Widget build(BuildContext context) {
    final pets = [
      for (final pet in ref.watch(petsProvider).value ?? const <Pet>[])
        if (!pet.isInMemory) pet,
    ];
    final pet = pets.where((pet) => pet.id == _petId).firstOrNull ?? pets.firstOrNull;
    final hasOtherVets = otherVets(
      ref.watch(favoriteVetsProvider).value ?? const <FavoriteVet>[],
    ).isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Urgence')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          const FirstCallCard(),
          if (pet != null) ...[
            const SectionTitle('À dire au téléphone'),
            if (pets.length > 1) ...[
              ChoiceChips(
                options: {for (final pet in pets) pet.id: pet.name},
                value: pet.id,
                onChanged: (id) => setState(() => _petId = id),
              ),
              const SizedBox(height: 12),
            ],
            PetFacts(pet),
          ],
          const SectionTitle('Autre chose ?'),
          TileCard(
            tiles: [
              _way(
                Icons.restaurant_outlined,
                'Il a avalé quelque chose',
                'Quoi faire, et les centres antipoison',
                '/urgence/poison',
              ),
              _way(
                Icons.my_location,
                'Un autre véto',
                hasOtherVets ? 'Tes autres vétos, et ceux autour de toi' : 'Ceux autour de toi',
                '/urgence/vetos',
              ),
              if (pet != null)
                _way(
                  Icons.directions_run,
                  lostLabel(pet),
                  'Une affiche à partager, et qui prévenir',
                  '/pets/${pet.id}/perdu',
                ),
            ],
          ),
          const SizedBox(height: 20),
          const EmergencyNumbersNote(),
        ],
      ),
    );
  }

  Widget _way(IconData icon, String title, String subtitle, String path) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: const LineEnd.page(),
    onTap: () => context.push(path),
  );
}
