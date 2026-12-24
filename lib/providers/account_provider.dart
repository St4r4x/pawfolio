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
bool needsOnboarding(User? user, {required String? seenBy}) =>
    user != null &&
    user.userMetadata?[onboardingKey] == onboardingPending &&
    user.id != seenBy;
