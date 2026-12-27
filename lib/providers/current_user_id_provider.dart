import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase's auth state, each time it changes. Without a connection, it reports
/// an error every few seconds as it fails to renew the session. The user is still
/// signed in, so those are left out.
Stream<AuthState> authChanges() => Supabase.instance.client.auth.onAuthStateChange.handleError(
  (Object error) => debugPrint('Could not renew the session: $error'),
);

/// Emits the current user id whenever Supabase's auth state changes (login,
/// logout, or switching accounts). Other providers watch this to invalidate
/// their cached data when the signed-in user changes.
final currentUserIdProvider = StreamProvider<String?>(
  (ref) => authChanges().map((event) => event.session?.user.id),
);

/// Who is signed in, for what is noted in their name. Listening while it is read matters: a
/// stream that nobody listens to is paused, and might never answer.
Future<String?> readCurrentUserId(ProviderContainer container) async {
  final user = container.listen(currentUserIdProvider.future, (_, _) {});
  try {
    return await user.read();
  } finally {
    user.close();
  }
}
