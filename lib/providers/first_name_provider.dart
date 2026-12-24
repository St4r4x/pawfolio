import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The first name given during onboarding, or null: it is optional.
final firstNameProvider = StreamProvider<String?>((ref) {
  return Supabase.instance.client.auth.onAuthStateChange.map((event) {
    final name = event.session?.user.userMetadata?['first_name'];
    return name is String && name.trim().isNotEmpty ? name.trim() : null;
  });
});
