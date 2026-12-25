import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../browser.dart';

enum LocationStatus { idle, loading, granted, denied, error }

class LocationState {
  const LocationState({this.status = LocationStatus.idle, this.position, this.errorMessage});

  final LocationStatus status;
  final LatLng? position;
  final String? errorMessage;
}

/// How long the phone may look for its position: inside, the GPS alone may never find it.
const _patience = Duration(seconds: 15);

/// A position this recent is still where the user is, or close enough to find a clinic.
const _recent = Duration(minutes: 5);

const _settings = LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: _patience);

LocationState _found(Position position) => LocationState(
  status: LocationStatus.granted,
  position: LatLng(position.latitude, position.longitude),
);

const _refused = LocationState(
  status: LocationStatus.denied,
  errorMessage: 'Localisation refusée — entre une adresse à la place.',
);

const _notFound = LocationState(
  status: LocationStatus.error,
  errorMessage: "Impossible d'obtenir ta position.",
);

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
    return _refused;
  }

  try {
    // What the phone already knows comes at once, without waking the GPS up.
    final known = await Geolocator.getLastKnownPosition();
    final position = known != null && DateTime.now().difference(known.timestamp) < _recent
        ? known
        : await Geolocator.getCurrentPosition(locationSettings: _settings);
    return _found(position);
  } catch (_) {
    return _notFound;
  }
}

/// The same from a browser. It asks for the permission by itself, along with the position,
/// and keeps the last one it knew to itself.
Future<LocationState> _findPositionInBrowser() async {
  try {
    final position = await Geolocator.getCurrentPosition(locationSettings: _settings);
    return _found(position);
  } on PermissionDeniedException {
    return _refused;
  } catch (_) {
    return _notFound;
  }
}

/// Finds the position once, for a page that keeps the answer to itself. Going through
/// [locationProvider] would start a search on the vets page too.
final positionFinderProvider = Provider<Future<LocationState> Function()>(
  (ref) => ref.watch(browserProvider) == null ? _findPosition : _findPositionInBrowser,
);

class LocationNotifier extends Notifier<LocationState> {
  @override
  LocationState build() => const LocationState();

  Future<void> useCurrentPosition() async {
    state = const LocationState(status: LocationStatus.loading);
    state = await ref.read(positionFinderProvider)();
  }
}

final locationProvider = NotifierProvider<LocationNotifier, LocationState>(LocationNotifier.new);
