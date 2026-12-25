import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationStatus { idle, loading, granted, denied, error }

class LocationState {
  const LocationState({this.status = LocationStatus.idle, this.position, this.errorMessage});

  final LocationStatus status;
  final LatLng? position;
  final String? errorMessage;
}

/// Asks the phone where it is, and for the permission to know it if need be.
Future<LocationState> _findPosition() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    return const LocationState(
      status: LocationStatus.denied,
      errorMessage: 'Active la localisation dans les réglages de ton appareil.',
    );
  }

  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
    return const LocationState(
      status: LocationStatus.denied,
      errorMessage: 'Localisation refusée — entre une adresse à la place.',
    );
  }

  try {
    final position = await Geolocator.getCurrentPosition();
    return LocationState(
      status: LocationStatus.granted,
      position: LatLng(position.latitude, position.longitude),
    );
  } catch (_) {
    return const LocationState(
      status: LocationStatus.error,
      errorMessage: 'Impossible d\'obtenir ta position.',
    );
  }
}

/// Finds the position once, for a page that keeps the answer to itself. Going through
/// [locationProvider] would start a search on the vets page too.
final positionFinderProvider = Provider<Future<LocationState> Function()>((ref) => _findPosition);

class LocationNotifier extends Notifier<LocationState> {
  @override
  LocationState build() => const LocationState();

  Future<void> useCurrentPosition() async {
    state = const LocationState(status: LocationStatus.loading);
    state = await ref.read(positionFinderProvider)();
  }
}

final locationProvider = NotifierProvider<LocationNotifier, LocationState>(LocationNotifier.new);
