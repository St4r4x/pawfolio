import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:pawfolio/providers/location_provider.dart';

Position _position(double latitude, DateTime at) => Position(
  latitude: latitude,
  longitude: 4.8,
  timestamp: at,
  accuracy: 100,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

/// A phone with the given answers.
class _Phone extends GeolocatorPlatform {
  _Phone({this.known, this.found, this.permission = LocationPermission.whileInUse});

  final Position? known;
  final Position? found;
  final LocationPermission permission;
  LocationSettings? asked;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async => permission;

  @override
  Future<Position?> getLastKnownPosition({bool forceLocationManager = false}) async => known;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async {
    asked = locationSettings;
    return found ?? (throw Exception('no position in time'));
  }
}

void main() {
  Future<LocationState> find(_Phone phone) {
    GeolocatorPlatform.instance = phone;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container.read(positionFinderProvider)();
  }

  final now = DateTime.now();

  test('a recent position is used as it is, without waking the GPS up', () async {
    final phone = _Phone(known: _position(45, now.subtract(const Duration(minutes: 2))));

    expect((await find(phone)).position, const LatLng(45, 4.8));
    expect(phone.asked, isNull);
  });

  test('an old one is not, and the phone cannot look for ever', () async {
    final phone = _Phone(
      known: _position(45, now.subtract(const Duration(hours: 2))),
      found: _position(48, now),
    );

    expect((await find(phone)).position, const LatLng(48, 4.8));
    expect(phone.asked!.timeLimit, isNotNull);
  });

  test('without a position, or the right to know it, it says so', () async {
    final lost = await find(_Phone());
    expect(lost.status, LocationStatus.error);
    expect(lost.errorMessage, isNotNull);

    final refused = await find(_Phone(permission: LocationPermission.deniedForever));
    expect(refused.status, LocationStatus.denied);
  });
}
