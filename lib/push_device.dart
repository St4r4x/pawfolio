import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'push_device_stub.dart' if (dart.library.js_interop) 'push_device_web.dart' as platform;

/// What the user answered when the browser asked about notifications.
enum PushPermission { notAsked, granted, denied }

/// How to reach a browser, as it says it itself: `{endpoint, keys: {p256dh, auth}}`.
typedef PushAddress = Map<String, dynamic>;

/// What a browser offers to receive notifications while the app is closed. On an iPhone, only
/// once the app is on the home screen.
abstract class PushDevice {
  bool get isSupported;

  PushPermission get permission;

  /// Has the browser ask the user. Safari only does right after a tap: to call before
  /// anything that takes time.
  Future<PushPermission> askForPermission();

  /// Null as long as it doesn't receive any.
  Future<PushAddress?> address();

  /// Starts receiving what is signed with the key that [publicKey] goes with.
  Future<PushAddress> subscribe(String publicKey);

  /// Whatever is still sent goes nowhere from then on.
  Future<void> unsubscribe();
}

final pushDeviceProvider = Provider<PushDevice>((ref) => platform.pushDevice());
