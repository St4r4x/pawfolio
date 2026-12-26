import 'package:supabase_flutter/supabase_flutter.dart';

import '../push_device.dart';

/// What the server has to announce in the browsers of the signed-in user.
abstract class PushRepository {
  /// What a browser needs to accept what the server sends.
  Future<String> publicKey();

  /// Replaces everything that was planned at [address] by [notices], see push_notices.dart.
  Future<void> plan(PushAddress address, List<Map<String, dynamic>> notices);

  /// Announces nothing there any more.
  Future<void> forget(PushAddress address);
}

class SupabasePushRepository implements PushRepository {
  SupabasePushRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<String> publicKey() async {
    final answer = await _client.functions.invoke('push', method: HttpMethod.get);
    return (answer.data as Map)['publicKey'] as String;
  }

  @override
  Future<void> plan(PushAddress address, List<Map<String, dynamic>> notices) =>
      _client.rpc<void>('plan_push_notices', params: {'device': address, 'notices': notices});

  @override
  Future<void> forget(PushAddress address) => _client.rpc<void>(
    'forget_push_device',
    params: {'device_endpoint': address['endpoint']},
  );
}
