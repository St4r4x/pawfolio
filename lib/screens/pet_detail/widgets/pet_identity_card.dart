import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../models/pet.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/fact_grid.dart';
import '../../../widgets/record_tile.dart';
import '../../../widgets/section_title.dart';
import '../../home/widgets/memory_form.dart';
import '../../home/widgets/pet_form.dart';
import 'breed_predispositions.dart';

/// What a vet asks at the counter.
class PetIdentityCard extends StatelessWidget {
  const PetIdentityCard({required this.pet, super.key});

  final Pet pet;

  @override
  Widget build(BuildContext context) {
    final Pet(:breed, :allergies, :conditions, :microchip, :tattoo) = pet;
    Widget copy(String number, String tooltip, String done) => IconButton(
      icon: const Icon(Icons.copy_outlined, size: 20),
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      tooltip: tooltip,
      onPressed: () async {
        final messenger = ScaffoldMessenger.of(context);
        await Clipboard.setData(ClipboardData(text: number));
        messenger.showSnackBar(SnackBar(content: Text(done)));
      },
    );
    void edit() => showFormSheet(context, PetForm(existing: pet));

    final facts = [
      if (allergies != null) Fact('Allergies', allergies),
      if (sexLabel(pet) case final sex?) Fact('Sexe', sex),
      if (conditions != null) Fact('Maladies chroniques', conditions),
      if (microchip != null)
        Fact(
          'Puce électronique',
          microchipLabel(microchip),
          trailing: copy(microchip, 'Copier le numéro de puce', 'Numéro de puce copié'),
        ),
      if (tattoo != null)
        Fact(
          'Tatouage',
          tattoo,
          trailing: copy(tattoo, 'Copier le numéro de tatouage', 'Numéro de tatouage copié'),
        ),
      // Its name is at the top of the page: this is about what the breed is prone to. Of no
      // use any more for a pet that died.
      if (breed != null && !pet.isInMemory && BreedPredispositionsButton.isUseful(breed))
        Fact('Race', breed, trailing: BreedPredispositionsButton(breed: breed)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Son identité',
          action: TextButton(onPressed: edit, child: const Text('Modifier')),
        ),
        if (pet.isInMemory) ...[
          TileCard(
            tiles: [
              ListTile(
                leading: const Icon(Icons.favorite_outline),
                title: const Text('En souvenir'),
                subtitle: const Text('Changer la date, ou reprendre ses rappels'),
                onTap: () => showFormSheet(context, MemoryForm(pet: pet)),
              ),
            ],
          ),
          if (facts.isNotEmpty) const SizedBox(height: 12),
        ],
        if (facts.isNotEmpty)
          Card(
            child: Padding(padding: const EdgeInsets.all(16), child: FactGrid(facts)),
          )
        else if (!pet.isInMemory)
          TileCard(
            tiles: [
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text("Compléter l'identité"),
                subtitle: const Text('Sexe, puce ou tatouage, allergies : ton véto les demande.'),
                onTap: edit,
              ),
            ],
          ),
      ],
    );
  }
}
