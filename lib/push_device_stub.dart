import 'push_device.dart';

/// Outside of a browser, see push_device_web.dart.
PushDevice pushDevice() => _NoPush();

class _NoPush implements PushDevice {
  @override
  bool get isSupported => false;

  @override
  PushPermission get permission => PushPermission.denied;

  @override
  Future<PushPermission> askForPermission() async => permission;

  @override
  Future<PushAddress?> address() async => null;

  @override
  Future<PushAddress> subscribe(String publicKey) => throw UnsupportedError('Not in a browser');

  @override
  Future<void> unsubscribe() async {}
}
