import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/link_opener_provider.dart';
import '../../../vets/vet_clinic.dart';

/// Calling a clinic, and getting there.
class VetActions extends ConsumerWidget {
  const VetActions(this.clinic, {this.onAddPhone, super.key});

  final VetClinic clinic;

  /// Offered in place of calling when the number is unknown.
  final VoidCallback? onAddPhone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> open(Uri link, String failure) async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await ref.read(linkOpenerProvider)(link);
      } catch (error) {
        debugPrint('$error');
        messenger.showSnackBar(SnackBar(content: Text(failure)));
      }
    }

    // Lined up with what is above.
    final style = TextButton.styleFrom(padding: const EdgeInsets.only(right: 12));
    return Wrap(
      spacing: 12,
      children: [
        if (clinic.phone case final phone?)
          TextButton.icon(
            style: style,
            onPressed: () => open(clinic.callLink!, 'Appel impossible. Le numéro est le $phone.'),
            icon: const Icon(Icons.call_outlined, size: 20),
            label: const Text('Appeler'),
          )
        else if (onAddPhone != null)
          TextButton.icon(
            style: style,
            onPressed: onAddPhone,
            icon: const Icon(Icons.add_call, size: 20),
            label: const Text('Ajouter le numéro'),
          ),
        if (clinic.directionsLink case final link?)
          TextButton.icon(
            style: style,
            onPressed: () => open(link, "Impossible d'ouvrir l'itinéraire."),
            icon: const Icon(Icons.directions_outlined, size: 20),
            label: const Text('Itinéraire'),
          ),
      ],
    );
  }
}
