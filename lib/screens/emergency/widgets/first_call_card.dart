import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../emergency.dart';
import '../../../models/favorite_vet.dart';
import '../../../providers/clock_provider.dart';
import '../../../providers/favorite_vets_provider.dart';
import '../../../vets/vet_clinic.dart';
import '../../../widgets/large_text.dart';
import '../../../widgets/line_end.dart';
import '../../../widgets/load_error.dart';
import 'call_button.dart';

/// The one number to call now, then those to try if nobody answers.
class FirstCallCard extends ConsumerWidget {
  const FirstCallCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final vets = ref.watch(favoriteVetsProvider);
    // The vet on duty doesn't wait for the user's own to be loaded.
    final vet = emergencyVet(vets.value ?? const <FavoriteVet>[]);
    final [first, ...others] = emergencyCalls(vet, ref.watch(clockProvider)());
    final hasNoVet = vets.hasValue && vet == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Card(
          child: WithFailure(
            builder: (context, onFailure) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (first.context case final about?) ...[
                        Text(about, style: text.bodySmall),
                        const SizedBox(height: 4),
                      ],
                      Semantics(header: true, child: Text(first.headline, style: text.titleLarge)),
                      const SizedBox(height: 12),
                      CallButton(
                        phone: first.phone,
                        who: _spoken(first, vet),
                        style: CallButtonStyle.first,
                        onFailure: onFailure,
                      ),
                      if (first.hint case final hint?) ...[
                        const SizedBox(height: 10),
                        Text(hint, style: text.bodySmall),
                      ],
                    ],
                  ),
                ),
                for (final call in others) ...[
                  const Divider(indent: 16, endIndent: 16),
                  _OtherCall(call, who: _spoken(call, vet), onFailure: onFailure),
                ],
                if (vet?.clinic case final clinic? when clinic.directionsLink != null) ...[
                  const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.directions_outlined),
                    title: const Text('Itinéraire'),
                    subtitle: Text(
                      ['Appelle avant de partir', ?clinic.address].join(' · '),
                    ),
                    trailing: const LineEnd.outside(),
                    onTap: () => openOrTell(
                      ref,
                      clinic.directionsLink!,
                      onFailure,
                      "Impossible d'ouvrir l'itinéraire.",
                    ),
                  ),
                ],
                if (hasNoVet) ...[
                  const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.add_call),
                    title: const Text('Ajoute ton véto'),
                    subtitle: const Text('Son numéro sera ici le jour où il le faudra.'),
                    trailing: const LineEnd.page(),
                    onTap: () => context.go('/vets'),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (vets case AsyncError(:final error) when !vets.hasValue)
          LoadError(error: error, onRetry: () => ref.invalidate(favoriteVetsProvider)),
      ],
    );
  }

  /// "Son" needs whose it is, once read on its own.
  static String _spoken(EmergencyCall call, FavoriteVet? vet) =>
      vet != null && call.phone == vet.clinic.onCallPhone
      ? 'le numéro de garde de ${vet.clinic.name}'
      : call.who;
}

/// Whom to call if the first one doesn't answer.
class _OtherCall extends StatelessWidget {
  const _OtherCall(this.call, {required this.who, required this.onFailure});

  final EmergencyCall call;
  final String who;
  final ValueChanged<String?> onFailure;

  @override
  Widget build(BuildContext context) {
    final button = CallButton(
      phone: call.phone,
      who: who,
      style: usesLargeText(context) ? CallButtonStyle.wide : CallButtonStyle.small,
      onFailure: onFailure,
    );
    final tile = ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 2, 12, 2),
      title: Text(call.who),
      subtitle: usesLargeText(context) ? null : Text(phoneLabel(call.phone)),
      trailing: usesLargeText(context) ? null : button,
    );
    return usesLargeText(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tile,
              Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: button),
            ],
          )
        : tile;
  }
}
