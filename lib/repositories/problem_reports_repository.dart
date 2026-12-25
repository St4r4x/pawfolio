import 'package:supabase_flutter/supabase_flutter.dart';

/// Where to tell what goes wrong in the app. Nobody can read it from there.
class ProblemReportsRepository {
  ProblemReportsRepository(this._client);

  final SupabaseClient _client;

  /// Only from an account, so that anyone can't fill the database.
  bool get canSend => _client.auth.currentUser != null;

  /// [message] is what the user wrote, [details] what the app noted by itself.
  Future<void> send({
    String? message,
    String? details,
    required String version,
    required String platform,
  }) => _client.from('problem_reports').insert({
    'message': message,
    'details': details,
    'version': version,
    'platform': platform,
  });
}
