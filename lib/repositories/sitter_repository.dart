import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../date_only.dart';
import '../doses.dart';
import '../models/moment.dart';
import '../models/sitter_sheet.dart';

/// What whoever has a sitter's link can see and do, without an account. The database looks at
/// the link each time.
class SitterRepository {
  SitterRepository(this._client);

  final SupabaseClient _client;

  /// The Supabase client itself insists for up to 45 seconds without a connection.
  static const _longest = Duration(seconds: 15);

  /// Null once the link no longer works, or when it never did.
  Future<SitterSheet?> fetch(String secret) async {
    // The database has no answer for one that was cut on its way.
    if (!_secret.hasMatch(secret)) return null;
    return switch (await _call('sitter_sheet', {'link': secret})) {
      final Map<String, dynamic> json => switch (SitterSheet.fromJson(json)) {
        // Its last pet was deleted, or died.
        SitterSheet(pets: []) => null,
        final sheet => sheet,
      },
      _ => null,
    };
  }

  /// Notes that a pet was just fed or taken out. Returns what [forget] needs, or null when the
  /// link doesn't work any more.
  Future<String?> note(String secret, String petId, MomentKind kind) async =>
      await _call('sitter_note_moment', {'link': secret, 'pet': petId, 'what': kind.name})
          as String?;

  Future<void> forget(String secret, String momentId) =>
      _call('sitter_forget_moment', {'link': secret, 'moment': momentId});

  /// Notes that a dose was given. False when somebody else had already, and null when the link
  /// doesn't work any more.
  Future<bool?> give(String secret, String treatmentId, Dose dose) async =>
      await _call('sitter_give_dose', _dose(secret, treatmentId, dose)) as bool?;

  Future<void> takeBack(String secret, String treatmentId, Dose dose) =>
      _call('sitter_take_back_dose', _dose(secret, treatmentId, dose));

  static Map<String, Object> _dose(String secret, String treatmentId, Dose dose) => {
    'link': secret,
    'treatment': treatmentId,
    'on_day': dateOnly(dose.day),
    'dose': dose.number,
  };

  Future<Object?> _call(String function, Map<String, Object> params) =>
      _client.rpc<Object?>(function, params: params).timeout(_longest);
}

final _secret = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');
