import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../app_config.dart';
import '../../../providers/link_opener_provider.dart';
import '../../../theme.dart';
import '../../../vets/vet_clinic.dart';

/// Where the clinics are, around the place that was searched for.
class VetsMap extends StatelessWidget {
  const VetsMap({
    required this.controller,
    required this.center,
    required this.clinics,
    required this.selectedId,
    required this.onSelected,
    super.key,
  });

  final MapController controller;
  final LatLng center;
  final List<VetClinic> clinics;
  final String? selectedId;
  final ValueChanged<VetClinic> onSelected;

  /// Shows the streets, or more of the country when the closest clinics are further than
  /// that: each level less shows twice as far.
  double get _zoom {
    final furthest = clinics.take(3).lastOrNull?.distanceMetersFrom(center) ?? 0;
    return 13 - max(0, log(furthest / 2000) / ln2);
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Stack(
      children: [
        FlutterMap(
          mapController: controller,
          options: MapOptions(
            initialCenter: center,
            initialZoom: _zoom,
            // Turning the map by accident helps nobody find a street.
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: AppConfig.mapTilesUrl,
              userAgentPackageName: 'com.pawfolio.pawfolio',
            ),
            MarkerLayer(
              markers: [
                Marker(point: center, width: 22, height: 22, child: const _Origin()),
                for (final clinic in clinics)
                  Marker(
                    point: clinic.position!,
                    width: 48,
                    height: 48,
                    child: _Pin(
                      name: clinic.name,
                      selected: clinic.id == selectedId,
                      onTap: () => onSelected(clinic),
                    ),
                  ),
              ],
            ),
          ],
        ),
        const Positioned(right: 0, bottom: 0, child: _Credit()),
      ],
    ),
  );
}

// The map stays light in dark mode, and so does everything drawn on it.
final _colors = pawfolioTheme.colorScheme;

class _Origin extends StatelessWidget {
  const _Origin();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Lieu recherché',
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _colors.onSurface,
        border: Border.all(color: _colors.surfaceContainer, width: 4),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
      ),
    ),
  );
}

class _Pin extends StatelessWidget {
  const _Pin({required this.name, required this.selected, required this.onTap});

  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: name,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: Container(
          width: selected ? 42 : 32,
          height: selected ? 42 : 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _colors.primary,
            border: Border.all(color: _colors.surfaceContainer, width: selected ? 3 : 2),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
          ),
          child: Icon(
            Icons.medical_services,
            size: selected ? 20 : 15,
            color: _colors.onPrimary,
          ),
        ),
      ),
    ),
  );
}

/// Required on every map drawn from OpenStreetMap's data.
class _Credit extends ConsumerWidget {
  const _Credit();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Material(
    color: _colors.surfaceContainer.withValues(alpha: 0.88),
    borderRadius: const BorderRadius.only(topLeft: Radius.circular(8)),
    child: InkWell(
      onTap: () async {
        try {
          await ref.read(linkOpenerProvider)(Uri.parse(AppConfig.mapCreditUrl));
        } catch (error) {
          debugPrint('$error');
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Text(
          AppConfig.mapCredit,
          style: pawfolioTheme.textTheme.bodySmall!.copyWith(fontSize: 11),
        ),
      ),
    ),
  );
}
