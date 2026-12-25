import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../repositories/account_repository.dart';
import 'current_user_id_provider.dart';

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => SupabaseAccountRepository(Supabase.instance.client),
);

/// The address the user signs in with.
final emailProvider = StreamProvider<String?>(
  (ref) => authChanges().map(
    (event) => event.session?.user.email,
  ),
);

/// Whether the welcome pages were finished or skipped since the app started.
/// The account remembers it too, but only once the server has answered.
class OnboardingSeenNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void markSeen(String? userId) => state = userId;
}

/// Id of the user who has just seen the welcome pages.
final onboardingSeenProvider = NotifierProvider<OnboardingSeenNotifier, String?>(
  OnboardingSeenNotifier.new,
);

/// Whether [user] has just signed up, and hasn't seen the welcome pages yet.
bool needsOnboarding(User? user, {required String? seenBy}) {
  if (user == null || user.id == seenBy) return false;
  return switch (user.userMetadata?[onboardingKey]) {
    onboardingPending => true,
    // Signing in with Google creates the account by itself, with nothing noted.
    // An account that was there before still says how it was first created.
    null => user.appMetadata['provider'] == 'google',
    _ => false,
  };
}
