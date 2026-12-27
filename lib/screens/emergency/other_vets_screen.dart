import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../emergency.dart';
import '../../formatting.dart';
import '../../models/favorite_vet.dart';
import '../../providers/clock_provider.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/vet_search_providers.dart';
import '../../vets/opening_hours.dart';
import '../../vets/vet_clinic.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/section_title.dart';
import '../../widgets/skeleton.dart';
import 'widgets/contact_card.dart';

/// The user's vets other than the one to call first, and those around.
class OtherVetsScreen extends ConsumerWidget {
  const OtherVetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final others = otherVets(ref.watch(favoriteVetsProvider).value ?? const <FavoriteVet>[]);
    return Scaffold(
      appBar: AppBar(title: const Text('Un autre véto')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          if (others.isNotEmpty) ...[
            _Cards([
              for (final vet in others)
                ContactCard.vet(
                  vet.clinic,
                  details: [
                    if (vet.clinic.takesEmergencies) 'Prend les urgences',
                    // Only whether it is worth calling now: the rest is on the page of the vets.
                    if (openingAt(vet.clinic.hours, ref.watch(clockProvider)())
                        case final opening?) ...[
                      opening.label,
                      if (vet.hoursSeenOn case final day?)
                        "D'après ses horaires vus le ${shortDate(day)}",
                    ],
                  ],
                ),
            ]),
            const SectionTitle('Autour de toi'),
          ],
          const _Nearby(),
        ],
      ),
    );
  }
}

/// Cards one under the other.
class _Cards extends StatelessWidget {
  const _Cards(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: children);
}

/// Those that say they take emergencies, then the closest ones.
class _Nearby extends ConsumerStatefulWidget {
  const _Nearby();

  @override
  ConsumerState<_Nearby> createState() => _NearbyState();
}

class _NearbyState extends ConsumerState<_Nearby> {
  /// Enough to find someone who answers, without a list to read.
  static const _shown = 5;

  bool _searching = false;
  String? _failure;
  ({LatLng from, List<VetClinic> clinics})? _found;

  Future<void> _search() async {
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _searching = true;
      _failure = null;
    });
    final LocationState(:position, :errorMessage) = await ref.read(positionFinderProvider)();
    final clinics = position == null
        ? null
        : await ref.read(vetSearchServiceProvider).nearby(position);
    if (clinics != null) keepFavoriteDetails(container, clinics).ignore();
    if (!mounted) return;
    setState(() {
      _searching = false;
      if (clinics == null) {
        _failure = errorMessage ?? "Impossible d'obtenir ta position.";
        return;
      }
      _found = (
        from: position!,
        clinics: [
          for (final emergencies in [true, false])
            for (final clinic in clinics)
              // The others are only worth showing with a number to call.
              if (clinic.takesEmergencies == emergencies && (emergencies || clinic.phone != null))
                clinic,
        ].take(_shown).toList(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    final now = ref.watch(clockProvider)();
    if (_searching) return Skeleton.list(lines: 2);
    return switch (_found) {
      (:final from, :final clinics) when clinics.isNotEmpty => _Cards([
        Text(
          'Leurs horaires viennent d\'OpenStreetMap et peuvent avoir changé : appelle d\'abord.',
          style: small,
        ),
        for (final clinic in clinics)
          ContactCard.vet(
            clinic,
            details: [
              [
                'À ${clinic.formattedDistanceFrom(from)}',
                if (clinic.takesEmergencies) 'prend les urgences',
              ].join(' · '),
              ?openingAt(clinic.hours, now)?.label,
              ...?openingHoursLines(clinic.hours),
            ],
          ),
      ]),
      final found => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_failure case final failure?) InlineError(failure),
          if (found != null)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Aucun numéro trouvé autour de toi. Vérifie ta connexion, ou essaie avec une '
                'adresse.',
              ),
            ),
          FilledButton.icon(
            onPressed: _search,
            icon: const Icon(Icons.my_location, size: 20),
            label: const Text('Chercher autour de moi'),
          ),
          TextButton(
            onPressed: () => context.go('/vets'),
            child: const Text('Chercher avec une adresse'),
          ),
        ],
      ),
    };
  }
}
