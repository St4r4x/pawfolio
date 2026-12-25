import 'package:supabase_flutter/supabase_flutter.dart';

import '../pet_photos.dart';
import 'calendar_repository.dart';
import 'documents_repository.dart';

/// Name of the user metadata that tells whether the welcome pages were seen.
/// Set to [onboardingPending] when signing up, so that accounts created before
/// it existed never see them.
const onboardingKey = 'onboarding';
const onboardingPending = 'pending';

/// The signed-in user's own account.
abstract class AccountRepository {
  /// What Google calls the user, for want of a first name of their own. Null for
  /// those who signed up with an address.
  String? get googleFirstName;

  /// Whether the user signs in with a password, as opposed to Google only.
  bool get hasPassword;

  Future<void> setPassword(String password);

  /// An empty name removes it.
  Future<void> setFirstName(String firstName);

  /// Remembers that the welcome pages were seen, on every device.
  Future<void> finishOnboarding();

  /// Signs out of this device only.
  Future<void> signOut();

  /// Deletes the account and everything in it, files included, then signs out.
  Future<void> delete();
}

class SupabaseAccountRepository implements AccountRepository {
  SupabaseAccountRepository(this._client);

  final SupabaseClient _client;

  /// How many files the storage API lists, and deletes, at a time.
  static const _pageSize = 100;

  @override
  String? get googleFirstName {
    final fullName = _client.auth.currentUser?.userMetadata?['full_name'];
    if (fullName is! String || fullName.trim().isEmpty) return null;
    return fullName.trim().split(RegExp(r'\s+')).first;
  }

  @override
  bool get hasPassword =>
      (_client.auth.currentUser?.appMetadata['providers'] as List?)?.contains('email') ?? false;

  @override
  Future<void> setPassword(String password) =>
      _client.auth.updateUser(UserAttributes(password: password));

  @override
  Future<void> signOut() => _client.auth.signOut();

  @override
  Future<void> setFirstName(String firstName) =>
      _client.auth.updateUser(UserAttributes(data: {'first_name': firstName.trim()}));

  @override
  Future<void> finishOnboarding() =>
      _client.auth.updateUser(UserAttributes(data: {onboardingKey: 'done'}));

  @override
  Future<void> delete() async {
    final userId = _client.auth.currentUser!.id;
    // Files first: they can only be deleted by their owner, through the storage
    // API. Should one of them fail, the account is still there to try again.
    for (final bucket in [petPhotosBucket, petDocumentsBucket, calendarsBucket]) {
      final storage = _client.storage.from(bucket);
      final files = await _filesIn(storage, userId);
      for (var start = 0; start < files.length; start += _pageSize) {
        await storage.remove(files.skip(start).take(_pageSize).toList());
      }
    }
    await _client.rpc<void>('delete_account');
    // The session went away with the account: only this device has to forget it.
    await _client.auth.signOut(scope: SignOutScope.local);
  }

  /// Path of every file in [folder], and in the folders inside it.
  Future<List<String>> _filesIn(StorageFileApi storage, String folder) async {
    final files = <String>[];
    for (var offset = 0; ; offset += _pageSize) {
      final page = await storage.list(
        path: folder,
        searchOptions: SearchOptions(limit: _pageSize, offset: offset),
      );
      for (final entry in page) {
        final path = '$folder/${entry.name}';
        // Only files have an id.
        if (entry.id == null) {
          files.addAll(await _filesIn(storage, path));
        } else {
          files.add(path);
        }
      }
      if (page.length < _pageSize) return files;
    }
  }
}
