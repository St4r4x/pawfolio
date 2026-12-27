import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/link_opener_provider.dart';
import '../../../vets/vet_clinic.dart';
import '../../../widgets/inline_error.dart';

/// Calling a clinic, getting there, or going to its site.
///
/// On a card, the first two only: they are what it is opened for, day after day.
class VetActions extends ConsumerStatefulWidget {
  const VetActions(this.clinic, {this.onAddPhone, this.onMore, super.key});

  final VetClinic clinic;

  /// Offered in place of calling when the number is unknown.
  final VoidCallback? onAddPhone;

  /// Opens a menu that has the rest. Null when there is none, and everything is here.
  final VoidCallback? onMore;

  @override
  ConsumerState<VetActions> createState() => _VetActionsState();
}

class _VetActionsState extends ConsumerState<VetActions> {
  /// Shown right here: a SnackBar would be behind the form of an appointment.
  String? _failure;

  Future<void> _open(Uri link, String failure) async {
    var opened = true;
    try {
      await ref.read(linkOpenerProvider)(link);
    } catch (error) {
      debugPrint('$error');
      opened = false;
    }
    if (mounted) setState(() => _failure = opened ? null : failure);
  }

  @override
  Widget build(BuildContext context) {
    final VetActions(:clinic, :onAddPhone, :onMore) = widget;
    // Lined up with what is above.
    final style = TextButton.styleFrom(padding: const EdgeInsets.only(right: 12));
    final actions = Wrap(
      spacing: 12,
      children: [
        if (clinic.phone case final phone?)
          TextButton.icon(
            style: style,
            onPressed: () => _open(
              clinic.callLink!,
              'Appel impossible. Le numéro est le ${phoneLabel(phone)}.',
            ),
            icon: const Icon(Icons.call_outlined, size: 20),
            label: const Text('Appeler'),
          )
        else if (onAddPhone != null)
          TextButton.icon(
            style: style,
            onPressed: onAddPhone,
            icon: const Icon(Icons.add_call, size: 20),
            // Short enough for the way there to stay on the same line.
            label: const Text('Numéro', semanticsLabel: 'Ajouter le numéro'),
          ),
        if (clinic.directionsLink case final link?)
          TextButton.icon(
            style: style,
            onPressed: () => _open(link, "Impossible d'ouvrir l'itinéraire."),
            icon: const Icon(Icons.directions_outlined, size: 20),
            label: const Text('Itinéraire'),
          ),
        if (clinic.website case final website? when onMore == null)
          TextButton.icon(
            style: style,
            onPressed: () => _open(
              Uri.parse(website),
              "Impossible d'ouvrir son site, ${websiteLabel(website)}.",
            ),
            icon: const Icon(Icons.language, size: 20),
            label: const Text('Son site'),
          ),
        if (clinic.onCallPhone case final phone? when onMore == null)
          TextButton.icon(
            style: style,
            onPressed: () => _open(
              phoneLink(phone),
              'Appel impossible. Le numéro de garde est le ${phoneLabel(phone)}.',
            ),
            icon: const Icon(Icons.bedtime_outlined, size: 20),
            label: const Text('Numéro de garde'),
          ),
        if (_failure case final failure?) InlineError(failure),
      ],
    );
    if (onMore == null) return actions;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: actions),
        // Screen readers have a button of the card's own for it.
        ExcludeSemantics(
          child: IconButton(
            icon: const Icon(Icons.more_horiz),
            tooltip: "Plus d'actions",
            onPressed: onMore,
          ),
        ),
      ],
    );
  }
}
