import 'package:supabase_flutter/supabase_flutter.dart';

/// Someone who sees the same pets as the user, or the user.
typedef HouseholdPerson = ({String userId, String? firstName});

/// An invitation the server turned down, with what to tell the user.
class RejectedInvitation implements Exception {
  const RejectedInvitation(this.message);

  final String message;
}

/// The messages raised by join_household, in the database.
const _rejections = {
  'invitation_unknown':
      "Ce code n'existe pas, a déjà servi ou n'est plus valable. Demande-en un nouveau.",
  'invitation_own': "C'est le code de ton propre foyer : donne-le à quelqu'un d'autre.",
  'household_already_shared':
      "Tu partages déjà un foyer. Quitte-le d'abord pour en rejoindre un autre.",
};

/// The people who share their pets with each other. The database decides what
/// each of them may see and change.
class HouseholdRepository {
  HouseholdRepository(this._client);

  final SupabaseClient _client;

  /// Everyone in the household, the user included. Empty before the first
  /// invitation.
  Future<List<HouseholdPerson>> fetchPeople() async {
    final rows = await _client.rpc<List<dynamic>>('household_people');
    return [
      for (final row in rows.cast<Map<String, dynamic>>())
        (userId: row['user_id'] as String, firstName: row['first_name'] as String?),
    ];
  }

  /// A code for one person to join. The previous one stops working.
  Future<String> invite() => _client.rpc<String>('invite_to_household');

  /// Throws a [RejectedInvitation] when [code] leads nowhere.
  Future<void> join(String code) async {
    try {
      await _client.rpc<void>('join_household', params: {'invitation': code});
    } on PostgrestException catch (error) {
      if (_rejections[error.message] case final message?) throw RejectedInvitation(message);
      rethrow;
    }
  }

  Future<void> leave() => _client.rpc<void>('leave_household');
}

/// "ABCD-EFGH": easier to copy by hand than eight characters in a row.
String invitationLabel(String code) =>
    code.length == 8 ? '${code.substring(0, 4)}-${code.substring(4)}' : code;
