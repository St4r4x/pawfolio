import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/emergency_numbers.dart';
import '../../../data/foods.dart';
import '../../../models/sitter_sheet.dart';
import '../../../providers/clock_provider.dart';
import '../../../sittings.dart';
import '../../../vets/opening_hours.dart';
import '../../../widgets/line_end.dart';
import '../../../widgets/record_tile.dart';
import '../../../widgets/section_title.dart';
import '../../emergency/poison_screen.dart';
import '../../emergency/widgets/call_button.dart';
import '../../emergency/widgets/contact_card.dart';

/// Whom to call when something is wrong: its people, their vet, then the vet on duty.
class HelpSection extends ConsumerWidget {
  const HelpSection(this.sheet, {required this.secret, super.key});

  final SitterSheet sheet;
  final String secret;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final species = sheet.pets
        .map((it) => it.pet.species)
        .where(foodSpecies.contains)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('En cas de besoin'),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            for (final contact in sheet.contacts)
              _HostCard(contact, host: sheet.host),
            if (sheet.vet case final vet?)
              ContactCard.vet(vet.clinic, details: [?openingAt(vet.clinic.hours, now)?.label]),
            ContactCard(
              name: 'Véto de garde',
              details: onCallVets.details,
              phone: onCallVets.phone,
            ),
            TileCard(
              tiles: [
                ListTile(
                  leading: const Icon(Icons.science_outlined),
                  title: const Text('Il a avalé quelque chose'),
                  subtitle: const Text('Quoi faire, et qui appeler.'),
                  trailing: const LineEnd.page(),
                  onTap: () => context.push('/garde/$secret/poison'),
                ),
                if (species != null)
                  ListTile(
                    leading: const Icon(Icons.restaurant_outlined),
                    title: const Text('Peut-il en manger\u00A0?'),
                    subtitle: const Text('Cherche un aliment ou une plante.'),
                    trailing: const LineEnd.page(),
                    onTap: () => context.push('/garde/$secret/aliments?espece=$species'),
                  ),
              ],
            ),
            const EmergencyNumbersNote(),
          ],
        ),
      ],
    );
  }
}

/// What its people wrote about how to reach them. Each number in it is one tap away.
class _HostCard extends StatelessWidget {
  const _HostCard(this.contact, {required this.host});

  final String contact;

  /// Their first name, when it is known.
  final String? host;

  @override
  Widget build(BuildContext context) {
    final phones = phonesIn(contact);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: WithFailure(
          builder: (context, onFailure) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                host == null ? 'À joindre' : 'Joindre $host',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              // A number alone is on its button already.
              if (phones.firstOrNull != contact.trim()) Text(contact),
              for (final phone in phones)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: CallButton(
                    phone: phone,
                    who: host ?? "la personne à joindre",
                    style: CallButtonStyle.wide,
                    onFailure: onFailure,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
