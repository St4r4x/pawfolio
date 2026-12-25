import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/providers/account_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

User _user({required String provider, String? onboarding}) => User(
  id: 'u1',
  aud: 'authenticated',
  appMetadata: {'provider': provider},
  userMetadata: {'onboarding': ?onboarding},
  createdAt: '2026-01-01T00:00:00Z',
);

void main() {
  test('the welcome pages wait for whoever has just signed up with an address', () {
    expect(needsOnboarding(_user(provider: 'email', onboarding: 'pending'), seenBy: null), isTrue);
    expect(needsOnboarding(_user(provider: 'email', onboarding: 'done'), seenBy: null), isFalse);
  });

  test('accounts created before the welcome pages existed never see them', () {
    expect(needsOnboarding(_user(provider: 'email'), seenBy: null), isFalse);
  });

  test('an account created by Google sees them once', () {
    expect(needsOnboarding(_user(provider: 'google'), seenBy: null), isTrue);
    expect(needsOnboarding(_user(provider: 'google'), seenBy: 'u1'), isFalse);
    expect(needsOnboarding(_user(provider: 'google', onboarding: 'done'), seenBy: null), isFalse);
  });

  test('nobody is welcomed before signing in', () {
    expect(needsOnboarding(null, seenBy: null), isFalse);
  });
}
