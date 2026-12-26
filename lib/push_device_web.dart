import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart';

import 'push_device.dart';

PushDevice pushDevice() => _BrowserPush();

class _BrowserPush implements PushDevice {
  @override
  bool get isSupported =>
      ['PushManager', 'Notification'].every((name) => globalContext.has(name)) &&
      (window.navigator as JSObject).has('serviceWorker');

  @override
  PushPermission get permission => _read(Notification.permission);

  static PushPermission _read(String permission) => switch (permission) {
    'granted' => PushPermission.granted,
    'denied' => PushPermission.denied,
    _ => PushPermission.notAsked,
  };

  @override
  Future<PushPermission> askForPermission() async =>
      _read((await Notification.requestPermission().toDart).toDart);

  /// The worker of web/service_worker.js, which shows what is received.
  Future<PushManager> get _manager async =>
      // It never comes in a private tab, where the worker is refused.
      (await window.navigator.serviceWorker.ready.toDart.timeout(const Duration(seconds: 10)))
          .pushManager;

  @override
  Future<PushAddress?> address() async => switch (await (await _manager)
      .getSubscription()
      .toDart) {
    final subscription? => _addressOf(subscription),
    null => null,
  };

  @override
  Future<PushAddress> subscribe(String publicKey) async => _addressOf(
    await (await _manager)
        .subscribe(
          PushSubscriptionOptionsInit(
            // Browsers refuse those that would show nothing.
            userVisibleOnly: true,
            applicationServerKey: base64Url.decode(base64Url.normalize(publicKey)).toJS,
          ),
        )
        .toDart,
  );

  @override
  Future<void> unsubscribe() async =>
      await (await (await _manager).getSubscription().toDart)?.unsubscribe().toDart;

  static PushAddress _addressOf(PushSubscription subscription) =>
      (subscription.toJSON().dartify()! as Map).cast<String, dynamic>();
}
