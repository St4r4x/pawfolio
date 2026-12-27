import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../vets/vet_clinic.dart';
import '../../../widgets/large_text.dart';
import 'call_button.dart';

/// Someone to call: who they are, their number, and the way there.
class ContactCard extends ConsumerWidget {
  const ContactCard({
    required this.name,
    required this.details,
    required this.phone,
    this.first = false,
    super.key,
  }) : onCallPhone = null,
       directions = null;

  ContactCard.vet(VetClinic clinic, {List<String> details = const [], super.key})
    : name = clinic.name,
      details = [?clinic.address, ...details],
      phone = clinic.phone,
      onCallPhone = clinic.onCallPhone,
      directions = clinic.directionsLink,
      first = false;

  final String name;
  final List<String> details;
  final String? phone;

  /// For when it is closed.
  final String? onCallPhone;
  final Uri? directions;

  /// Whether it is the one to call before any other on the page.
  final bool first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: WithFailure(
          builder: (context, onFailure) {
            Widget button(String phone, String who) => CallButton(
              phone: phone,
              who: who,
              style: first ? CallButtonStyle.first : CallButtonStyle.wide,
              onFailure: onFailure,
            );
            final call = switch (phone) {
              final phone? => button(phone, name),
              null => Text("Son numéro n'est pas connu.", style: text.bodySmall),
            };
            final way = switch (directions) {
              final link? => TextButton(
                onPressed: () =>
                    openOrTell(ref, link, onFailure, "Impossible d'ouvrir l'itinéraire."),
                child: const Text('Itinéraire'),
              ),
              null => null,
            };
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(name, style: text.titleMedium),
                if (details.isNotEmpty) Text(details.join('\n'), style: text.bodySmall),
                const SizedBox(height: 12),
                if (usesLargeText(context)) ...[call, ?way] else Row(children: [Expanded(child: call), ?way]),
                if (onCallPhone case final phone?) ...[
                  const SizedBox(height: 12),
                  Text("Quand c'est fermé", style: text.bodySmall),
                  const SizedBox(height: 6),
                  button(phone, 'le numéro de garde de $name'),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
