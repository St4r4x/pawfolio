import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../models/favorite_vet.dart';
import '../../motion.dart';
import '../../providers/clock_provider.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/vet_search_providers.dart';
import '../../vets/opening_hours.dart';
import '../../vets/vet_clinic.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/emergency_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/load_error.dart';
import '../../widgets/skeleton.dart';
import 'widgets/favorite_vet_form.dart';
import 'widgets/vet_card.dart';
import 'widgets/vets_map.dart';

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

  /// The clinic picked on the map or in the list.
  String? _selectedId;

  /// Whether to leave out the clinics that are closed, or that don't say.
  bool _onlyOpen = false;

  /// Each result's card, to bring the picked one into view.
  final _cards = <String, GlobalKey>{};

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
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _state = const _Loading());
    final clinics = await ref.read(vetSearchServiceProvider).nearby(center);
    keepFavoriteDetails(container, clinics).ignore();
    if (!mounted) return;
    setState(() {
      _state = _Success(center: center, clinics: clinics);
      _selectedId = null;
      _onlyOpen = false;
      _cards.clear();
    });
  }

  void _clear() {
    _addressController.clear();
    setState(() => _state = const _Idle());
  }

  /// Then back to the favorites, where the new one is.
  Future<void> _addByHand() async {
    if (await showFormSheet(context, const FavoriteVetForm()) && mounted) _clear();
  }

  void _locate() => ref.read(locationProvider.notifier).useCurrentPosition();

  void _select(VetClinic clinic) {
    setState(() => _selectedId = clinic.id);
    _mapController.move(clinic.position!, 15);
    final card = _cards[clinic.id]?.currentContext;
    if (card == null) return;
    Scrollable.ensureVisible(
      card,
      alignment: 0.1,
      duration: AppMotion.durationOrInstant(context, AppMotion.transitionDuration),
    );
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
      appBar: AppBar(
        title: const Text('Vétérinaires'),
        actions: const [
          Padding(padding: EdgeInsets.only(right: 20), child: EmergencyButton()),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: TextField(
                    controller: _addressController,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Adresse ou ville',
                      fillColor: Theme.of(context).colorScheme.surfaceContainer,
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_state is! _Idle && _state is! _Loading)
                            IconButton(
                              icon: const Icon(Icons.close, size: 20),
                              tooltip: 'Effacer la recherche',
                              onPressed: _clear,
                            ),
                          IconButton(
                            icon: const Icon(Icons.search),
                            tooltip: 'Rechercher',
                            onPressed: _searchAddress,
                          ),
                        ],
                      ),
                    ),
                    onSubmitted: (_) => _searchAddress(),
                  ),
                ),
                IconButton.filledTonal(
                  icon: const Icon(Icons.my_location, size: 22),
                  tooltip: 'Utiliser ma position',
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(52),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _locate,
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
      AsyncValue(:final value?) => _Favorites(
        onePerClinic(value),
        onLocate: _locate,
        onAddByHand: _addByHand,
      ),
      AsyncError(:final error) => LoadError(
        error: error,
        onRetry: () => ref.invalidate(favoriteVetsProvider),
      ),
      _ => const _LoadingCards(),
    },
    _Loading() => const _LoadingCards(),
    _Failure(:final message) => EmptyState(
      illustration: const Icon(Icons.location_off_outlined, size: 64),
      title: message,
    ),
    _Success(:final clinics) when clinics.isEmpty => EmptyState(
      illustration: const Icon(Icons.location_off_outlined, size: 64),
      title: 'Aucun vétérinaire trouvé à proximité',
      subtitle: 'Essaie avec le nom de la ville la plus proche.',
      action: _AddByHand(onPressed: _addByHand),
    ),
    _Success(:final center, clinics: final all) => LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Container(
            // Leaves room to the list, even on a phone held sideways.
            height: (constraints.maxHeight * 0.42).clamp(0.0, 300.0),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: VetsMap(
              controller: _mapController,
              center: center,
              clinics: _onlyOpen ? _open(all) : all,
              selectedId: _selectedId,
              onSelected: _select,
            ),
          ),
          Expanded(child: _buildResults(center, all)),
        ],
      ),
    ),
  };

  List<VetClinic> _open(List<VetClinic> clinics) {
    final now = ref.watch(clockProvider)();
    return [
      for (final clinic in clinics)
        if (openingAt(clinic.hours, now)?.isOpen ?? false) clinic,
    ];
  }

  Widget _buildResults(LatLng center, List<VetClinic> all) {
    final favorites = ref.watch(favoriteVetsProvider).value ?? const <FavoriteVet>[];
    final open = _open(all);
    final clinics = _onlyOpen ? open : all;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Semantics(
            header: true,
            child: Text(
              clinics.length == 1
                  ? '1 vétérinaire à proximité'
                  : '${clinics.length} vétérinaires à proximité',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          if (open.isNotEmpty || _onlyOpen)
            Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                label: Text('Ouverts maintenant (${open.length})'),
                // The theme only knows about the other kind of chip.
                labelStyle: _onlyOpen ? Theme.of(context).chipTheme.secondaryLabelStyle : null,
                selected: _onlyOpen,
                onSelected: (onlyOpen) => setState(() => _onlyOpen = onlyOpen),
              ),
            ),
          for (final clinic in clinics)
            _buildResult(
              clinic,
              favorites.where((vet) => vet.clinic.id == clinic.id).firstOrNull,
              center,
            ),
          _AddByHand(onPressed: _addByHand),
        ],
      ),
    );
  }

  Widget _buildResult(VetClinic clinic, FavoriteVet? favorite, LatLng center) => VetCard(
    key: _cards.putIfAbsent(clinic.id, GlobalKey.new),
    // Corrected by hand, a favorite knows better than the search.
    clinic: favorite?.clinic ?? clinic,
    favorite: favorite,
    found: clinic,
    distance: clinic.formattedDistanceFrom(center),
    selected: clinic.id == _selectedId,
    onTap: () => _select(clinic),
  );
}

class _LoadingCards extends StatelessWidget {
  const _LoadingCards();

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Skeleton.list(),
  );
}

/// For a clinic that no search finds.
class _AddByHand extends StatelessWidget {
  const _AddByHand({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onPressed,
    icon: const Icon(Icons.add, size: 20),
    label: const Text('Ajouter un vétérinaire à la main'),
  );
}

/// Shown until something is searched for.
class _Favorites extends StatelessWidget {
  const _Favorites(this.vets, {required this.onLocate, required this.onAddByHand});

  final List<FavoriteVet> vets;
  final VoidCallback onLocate;
  final VoidCallback onAddByHand;

  @override
  Widget build(BuildContext context) {
    if (vets.isEmpty) {
      return EmptyState(
        illustration: const Icon(Icons.favorite_border, size: 64),
        title: 'Cherche des vétérinaires près de chez toi',
        subtitle: "Garde le tien en favori pour l'appeler et y aller en un geste.",
        action: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            FilledButton.icon(
              onPressed: onLocate,
              icon: const Icon(Icons.my_location, size: 22),
              label: const Text('Chercher autour de moi'),
            ),
            _AddByHand(onPressed: onAddByHand),
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        Semantics(
          header: true,
          child: Text('Mes vétérinaires', style: Theme.of(context).textTheme.titleLarge),
        ),
        for (final vet in vets)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: VetCard(
              clinic: vet.clinic,
              favorite: vet,
              onTap: () => showFormSheet(context, FavoriteVetForm(vet: vet)),
            ),
          ),
        const SizedBox(height: 12),
        _AddByHand(onPressed: onAddByHand),
      ],
    );
  }
}
