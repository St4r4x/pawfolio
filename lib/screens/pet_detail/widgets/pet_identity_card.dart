import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../models/pet.dart';
import '../../../pet_tag.dart';
import '../../../travel.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/record_tile.dart';
import '../../home/widgets/memory_form.dart';
import '../../home/widgets/pet_form.dart';
import '../care_sheet_form.dart';

/// What a vet asks at the counter, and the way to the pet's papers.
class PetIdentityCard extends StatelessWidget {
  const PetIdentityCard({required this.pet, required this.documentCount, super.key});

  final Pet pet;
  final int documentCount;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    ListTile tile(
      IconData icon,
      String title,
      String subtitle, {
      IconData? trailing,
      String? trailingLabel,
      VoidCallback? onTap,
    }) => ListTile(
      leading: CircleAvatar(
        backgroundColor: colors.surfaceContainerHighest,
        foregroundColor: colors.onSurface,
        child: Icon(icon, size: 20),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: trailing == null
          ? null
          : Icon(trailing, size: 20, color: colors.onSurfaceVariant, semanticLabel: trailingLabel),
      onTap: onTap,
    );

    final sex = sexLabel(pet);
    final Pet(:allergies, :conditions, :microchip, :tattoo) = pet;
    Future<void> copy(String number, String done) async {
      final messenger = ScaffoldMessenger.of(context);
      await Clipboard.setData(ClipboardData(text: number));
      messenger.showSnackBar(SnackBar(content: Text(done)));
    }

    return TileCard(
      tiles: [
        if (pet.isInMemory)
          tile(
            Icons.favorite_outline,
            'En souvenir',
            'Changer la date, ou reprendre ses rappels',
            trailing: Icons.edit_outlined,
            trailingLabel: 'Modifier',
            onTap: () => showFormSheet(context, MemoryForm(pet: pet)),
          ),
        if (allergies != null) tile(Icons.warning_amber_outlined, allergies, 'Allergies'),
        if (conditions != null)
          tile(Icons.monitor_heart_outlined, conditions, 'Maladies chroniques'),
        if (sex != null) tile(Icons.pets_outlined, sex, 'Sexe'),
        if (microchip != null)
          tile(
            Icons.memory_outlined,
            microchipLabel(microchip),
            'Puce électronique',
            trailing: Icons.copy_outlined,
            trailingLabel: 'Copier',
            onTap: () => copy(microchip, 'Numéro de puce copié'),
          ),
        if (tattoo != null)
          tile(
            Icons.fingerprint,
            tattoo,
            'Tatouage',
            trailing: Icons.copy_outlined,
            trailingLabel: 'Copier',
            onTap: () => copy(tattoo, 'Numéro de tatouage copié'),
          ),
        if ((allergies ?? conditions ?? sex ?? microchip ?? tattoo) == null && !pet.isInMemory)
          tile(
            Icons.badge_outlined,
            "Compléter l'identité",
            'Sexe, puce ou tatouage, allergies : ton véto les demande.',
            trailing: Icons.add,
            onTap: () => showFormSheet(context, PetForm(existing: pet)),
          ),
        tile(
          Icons.folder_open_outlined,
          'Documents',
          switch (documentCount) {
            0 => 'Ordonnances, analyses, passeport…',
            1 => '1 fichier',
            _ => '$documentCount fichiers',
          },
          trailing: Icons.chevron_right,
          onTap: () => context.push('/pets/${pet.id}/documents'),
        ),
        if (!pet.isInMemory)
          tile(
            Icons.house_outlined,
            'Faire garder ${pet.name}',
            'Repas, traitements, véto en une fiche',
            trailing: Icons.chevron_right,
            onTap: () => showFormSheet(context, CareSheetForm(pet: pet)),
          ),
        if (canWearTag(pet))
          tile(
            Icons.qr_code_2,
            'QR code pour sa médaille',
            "Qui le trouve le scanne et t'appelle",
            trailing: Icons.chevron_right,
            onTap: () => context.push('/pets/${pet.id}/medaille'),
          ),
        if (canCheckTravel(pet))
          tile(
            Icons.luggage_outlined,
            'Prêt à voyager ?',
            'Puce, vaccin et passeport à vérifier',
            trailing: Icons.chevron_right,
            onTap: () => context.push('/pets/${pet.id}/voyage'),
          ),
      ],
    );
  }
}
