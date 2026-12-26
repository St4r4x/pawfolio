import 'package:pawfolio/push_device.dart';
import 'package:pawfolio/repositories/push_repository.dart';

/// A browser that can receive notifications, and what the server has to send there.
class FakePush implements PushDevice, PushRepository {
  FakePush({this.permission = PushPermission.notAsked, bool isOn = false})
    : _address = isOn ? _here : null;

  static const PushAddress _here = {'endpoint': 'https://push.example/1'};

  @override
  bool isSupported = true;

  @override
  PushPermission permission;

  /// What the user answers.
  PushPermission answer = PushPermission.granted;

  PushAddress? _address;

  /// Everything that was planned, each time.
  final plans = <List<Map<String, dynamic>>>[];
  final forgotten = <PushAddress>[];
  Object? failure;

  /// In the order they were made.
  final calls = <String>[];

  @override
  Future<PushPermission> askForPermission() async {
    calls.add('ask');
    return permission = answer;
  }

  @override
  Future<PushAddress?> address() async => _address;

  @override
  Future<PushAddress> subscribe(String publicKey) async {
    calls.add('subscribe $publicKey');
    return _address = _here;
  }

  @override
  Future<void> unsubscribe() async {
    calls.add('unsubscribe');
    _address = null;
  }

  @override
  Future<String> publicKey() async {
    calls.add('key');
    return 'k';
  }

  @override
  Future<void> plan(PushAddress address, List<Map<String, dynamic>> notices) async {
    if (failure case final failure?) throw failure;
    plans.add(notices);
  }

  @override
  Future<void> forget(PushAddress address) async {
    if (failure case final failure?) throw failure;
    forgotten.add(address);
  }
}
