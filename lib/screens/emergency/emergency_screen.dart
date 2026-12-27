import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../data/emergency_numbers.dart';
import '../../lost_pet.dart';
import '../../formatting.dart';
import '../../models/favorite_vet.dart';
import '../../models/pet.dart';
import '../../providers/clock_provider.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/link_opener_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/vet_search_providers.dart';
import '../../vets/opening_hours.dart';
import '../../vets/vet_clinic.dart';
import '../../widgets/foods_tile.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/large_text.dart';
import '../../widgets/load_error.dart';
import '../../widgets/pet_avatar.dart';
import '../../widgets/record_tile.dart';
import '../../widgets/skeleton.dart';
import 'widgets/pet_facts.dart';

/// Whom to call when a pet is in danger, and what to tell them. Everything but the clinics
/// around is there without a connection.
class EmergencyScreen extends ConsumerWidget {
  const EmergencyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final small = Theme.of(context).textTheme.bodySmall;
    final pets = [
      for (final pet in ref.watch(petsProvider).value ?? const <Pet>[])
        if (!pet.isInMemory) pet,
    ];
    final ownVets = ref.watch(favoriteVetsProvider).value ?? const <FavoriteVet>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Urgence')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          const Text('Appelle avant de partir : on te dira quoi faire, et où aller.'),
          const _Title('Ton véto'),
          const _OwnVets(),
          const SizedBox(height: 12),
          Text(
            ownVets.any((vet) => vet.clinic.onCallPhone != null)
                ? 'Pas de réponse ? Appelle le véto de garde, juste en dessous.'
                : 'Fermé ? Appelle quand même : son répondeur dit souvent qui est de garde. Une '
                      'fois connu, ce numéro se note dans la fiche de ton véto.',
            style: small,
          ),
          const _Title('Le véto de garde'),
          _Contact(name: onCallVets.name, details: onCallVets.details, phone: onCallVets.phone),
          const _Title('Autour de toi'),
          const _Nearby(),
          const _Title('Il a avalé quelque chose ?'),
          const _Poison(),
          if (pets.isNotEmpty) ...[
            const _Title('À dire au téléphone'),
            PetFacts(pets),
            const _Title("Il s'est sauvé ?"),
            TileCard(
              tiles: [
                for (final pet in pets)
                  ListTile(
                    leading: PetAvatar(species: pet.species, photoUrl: pet.photoUrl),
                    title: Text(lostLabel(pet)),
                    subtitle: const Text('Une affiche à partager, et qui prévenir'),
                    trailing: const Icon(Icons.chevron_right, size: 20),
                    onTap: () => context.push('/pets/${pet.id}/perdu'),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Numéros pour la France, vérifiés en $emergencyNumbersCheckedOn.',
            style: small,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}

/// Someone to call: who they are, their number, and the way there.
class _Contact extends ConsumerStatefulWidget {
  const _Contact({required this.name, required this.details, required this.phone})
    : onCallPhone = null,
      directions = null;

  _Contact.vet(VetClinic clinic, {List<String> details = const []})
    : name = clinic.name,
      details = [?clinic.address, ...details],
      phone = clinic.phone,
      onCallPhone = clinic.onCallPhone,
      directions = clinic.directionsLink;

  final String name;
  final List<String> details;
  final String? phone;

  /// For when it is closed.
  final String? onCallPhone;
  final Uri? directions;

  @override
  ConsumerState<_Contact> createState() => _ContactState();
}

class _ContactState extends ConsumerState<_Contact> {
  String? _failure;

  Future<void> _open(Uri link, String failure) async {
    setState(() => _failure = null);
    try {
      await ref.read(linkOpenerProvider)(link);
    } catch (error) {
      debugPrint('$error');
      if (mounted) setState(() => _failure = failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final _Contact(:name, :details, :phone, :onCallPhone, :directions) = widget;
    final text = Theme.of(context).textTheme;
    Widget button(String phone, String who) => FilledButton.icon(
      onPressed: () => _open(
        phoneLink(phone),
        "Impossible d'ouvrir le téléphone. Compose le ${phoneLabel(phone)}.",
      ),
      icon: const Icon(Icons.call, size: 20),
      // The number is there to be typed on another phone too.
      label: Text(phoneLabel(phone), semanticsLabel: 'Appeler $who, ${phoneLabel(phone)}'),
    );
    final call = phone == null
        ? Text("Son numéro n'est pas connu.", style: text.bodySmall)
        : button(phone, name);
    final way = directions == null
        ? null
        : TextButton(
            onPressed: () => _open(directions, "Impossible d'ouvrir l'itinéraire."),
            child: const Text('Itinéraire'),
          );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(name, style: text.titleMedium),
            if (details.isNotEmpty) Text(details.join('\n'), style: text.bodySmall),
            const SizedBox(height: 12),
            if (usesLargeText(context)) ...[call, ?way] else Row(children: [Expanded(child: call), ?way]),
            if (onCallPhone != null) ...[
              const SizedBox(height: 12),
              Text("Quand c'est fermé", style: text.bodySmall),
              const SizedBox(height: 6),
              button(onCallPhone, 'le numéro de garde de $name'),
            ],
            if (_failure case final failure?) InlineError(failure),
          ],
        ),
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

class _OwnVets extends ConsumerWidget {
  const _OwnVets();

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(favoriteVetsProvider)) {
    AsyncValue(value: final vets?) when vets.isNotEmpty => _Cards([
      for (final vet in onePerClinic(vets))
        _Contact.vet(
          vet.clinic,
          details: [
            if (vet.clinic.takesEmergencies) 'Prend les urgences',
            // Only whether it is worth calling now: the rest is on the page of the vets.
            if (openingAt(vet.clinic.hours, ref.watch(clockProvider)()) case final opening?) ...[
              opening.label,
              if (vet.hoursSeenOn case final day?)
                "D'après ses horaires vus le ${shortDate(day)}",
            ],
          ],
        ),
    ]),
    AsyncValue(hasValue: true) => TileCard(
      tiles: [
        ListTile(
          leading: const Icon(Icons.add_call),
          title: const Text('Ajoute ton véto'),
          subtitle: const Text('Son numéro sera ici le jour où il le faudra.'),
          trailing: const Icon(Icons.chevron_right, size: 20),
          onTap: () => context.go('/vets'),
        ),
      ],
    ),
    AsyncError(:final error) => LoadError(
      error: error,
      onRetry: () => ref.invalidate(favoriteVetsProvider),
    ),
    _ => Skeleton.list(lines: 1),
  };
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
          _Contact.vet(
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

class _Poison extends ConsumerWidget {
  const _Poison();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = poisonCentersAnswer(ref.watch(clockProvider)());
    return _Cards([
      const Text(
        'Ne le fais pas vomir. Ne lui donne ni lait, ni médicament. Garde l\'emballage, ou un '
        'morceau de la plante.',
      ),
      if (!open)
        const Text("Ces centres répondent à partir de 8 h 30. D'ici là, appelle le véto de garde."),
      for (final (:name, :fullName, :phone) in poisonCenters)
        _Contact(
          name: name,
          details: [fullName, 'Tous les jours, de 8 h 30 à minuit'],
          phone: phone,
        ),
      const FoodsTile(),
    ]);
  }
}
