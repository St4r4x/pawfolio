import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../models/favorite_vet.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/vet_search_providers.dart';
import '../../theme.dart';
import '../../vets/vet_clinic.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/load_error.dart';
import 'widgets/favorite_vet_form.dart';
import 'widgets/vet_card.dart';

sealed class _VetsSearchState {
  const _VetsSearchState();
}

class _Idle extends _VetsSearchState {
  const _Idle();
}

class _Loading extends _VetsSearchState {
  const _Loading();
}

class _Failure extends _VetsSearchState {
  const _Failure(this.message);
  final String message;
}

class _Success extends _VetsSearchState {
  const _Success({required this.center, required this.clinics});
  final LatLng center;
  final List<VetClinic> clinics;
}

class VetsScreen extends ConsumerStatefulWidget {
  const VetsScreen({super.key});

  @override
  ConsumerState<VetsScreen> createState() => _VetsScreenState();
}

class _VetsScreenState extends ConsumerState<VetsScreen> {
  final _addressController = TextEditingController();
  final _mapController = MapController();
  _VetsSearchState _state = const _Idle();

  @override
  void dispose() {
    _addressController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _searchAddress() async {
    final address = _addressController.text.trim();
    if (address.isEmpty) return;
    setState(() => _state = const _Loading());
    final coords = await ref.read(geocodingServiceProvider).geocode(address);
    if (!mounted) return;
    if (coords == null) {
      setState(() => _state = const _Failure('Adresse introuvable.'));
      return;
    }
    await _searchNear(coords);
  }

  Future<void> _searchNear(LatLng center) async {
    setState(() => _state = const _Loading());
    final clinics = await ref.read(vetSearchServiceProvider).nearby(center);
    if (!mounted) return;
    setState(() => _state = _Success(center: center, clinics: clinics));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<LocationState>(locationProvider, (previous, next) {
      switch (next.status) {
        case LocationStatus.granted:
          if (next.position != null) _searchNear(next.position!);
        case LocationStatus.denied:
        case LocationStatus.error:
          setState(() => _state = _Failure(next.errorMessage ?? 'Erreur de localisation.'));
        case LocationStatus.loading:
          setState(() => _state = const _Loading());
        case LocationStatus.idle:
          break;
      }
    });
    return Scaffold(
      appBar: AppBar(title: const Text('Vétérinaires')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _addressController,
                    decoration: InputDecoration(
                      labelText: 'Adresse',
                      suffixIcon: _state is _Idle || _state is _Loading
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close, size: 20),
                              tooltip: 'Effacer la recherche',
                              onPressed: () {
                                _addressController.clear();
                                setState(() => _state = const _Idle());
                              },
                            ),
                    ),
                    onSubmitted: (_) => _searchAddress(),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.search),
                  tooltip: 'Rechercher',
                  onPressed: _searchAddress,
                ),
                IconButton(
                  icon: const Icon(Icons.my_location),
                  tooltip: 'Utiliser ma position',
                  onPressed: () => ref.read(locationProvider.notifier).useCurrentPosition(),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() => switch (_state) {
    _Idle() => switch (ref.watch(favoriteVetsProvider)) {
      AsyncValue(:final value?) => _Favorites(value),
      AsyncError(:final error) => LoadError(
        error: error,
        onRetry: () => ref.invalidate(favoriteVetsProvider),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    },
    _Loading() => const Center(child: CircularProgressIndicator()),
    _Failure(:final message) => Center(child: Text(message)),
    _Success(:final clinics) when clinics.isEmpty => const EmptyState(
      illustration: Icon(Icons.location_off_outlined, size: 64),
      title: 'Aucun vétérinaire trouvé à proximité',
    ),
    _Success(:final center, :final clinics) => Column(
      children: [
        SizedBox(
          height: 240,
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(initialCenter: center, initialZoom: 13),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.pawfolio.pawfolio',
              ),
              // The map stays light in dark mode, and so do its markers.
              MarkerLayer(
                markers: [
                  Marker(
                    point: center,
                    child: Icon(Icons.my_location, color: pawfolioTheme.colorScheme.onSurface),
                  ),
                  for (final clinic in clinics)
                    Marker(
                      point: LatLng(clinic.latitude, clinic.longitude),
                      child: Icon(Icons.local_hospital, color: pawfolioTheme.colorScheme.primary),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: clinics.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final clinic = clinics[index];
              final favorite = (ref.watch(favoriteVetsProvider).value ?? const <FavoriteVet>[])
                  .where((vet) => vet.clinic.id == clinic.id)
                  .firstOrNull;
              return VetCard(
                // Corrected by hand, a favorite knows better than the search.
                clinic: favorite?.clinic ?? clinic,
                favorite: favorite,
                distance: clinic.formattedDistanceFrom(center),
                onTap: () => _mapController.move(LatLng(clinic.latitude, clinic.longitude), 15),
              );
            },
          ),
        ),
      ],
    ),
  };
}

/// Shown until something is searched for.
class _Favorites extends StatelessWidget {
  const _Favorites(this.vets);

  final List<FavoriteVet> vets;

  @override
  Widget build(BuildContext context) {
    if (vets.isEmpty) {
      return const EmptyState(
        illustration: Icon(Icons.favorite_border, size: 64),
        title: 'Cherche des vétérinaires près de chez toi.',
        subtitle: 'Garde le tien en favori pour l\'appeler et y aller en un geste.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        Text('Mes vétérinaires', style: Theme.of(context).textTheme.titleLarge),
        for (final vet in vets)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: VetCard(
              clinic: vet.clinic,
              favorite: vet,
              onTap: () => showFormSheet(context, FavoriteVetForm(vet: vet)),
            ),
          ),
      ],
    );
  }
}
