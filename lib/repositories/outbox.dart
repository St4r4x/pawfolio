import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException, PostgrestException;

import '../error_message.dart';
import 'change.dart';

const _prefix = 'outbox/';

/// What was noted without a connection, kept on the phone until the server hears of it, in
/// the order it was noted.
class Outbox {
  Outbox({
    required this.userId,
    required this.send,
    required this.isOffline,
    required this.onCount,
    required this.onSent,
    required this.onTwice,
    required this.onRefused,
    required this.onCaughtUp,
    this.patience = const Duration(seconds: 6),
    this.longest = const Duration(seconds: 20),
  });

  /// The signed-in user. What someone noted is theirs to send.
  final String? Function() userId;

  /// Tells the server.
  final SaveChange send;

  /// Whether the server is known to be out of reach: no need to wait to find out again.
  final bool Function() isOffline;

  /// Called with how many changes are left to send, each time it may have changed.
  final ValueChanged<int> onCount;

  /// Called each time the server has heard of a change.
  final Future<void> Function(Change change) onSent;

  /// Called for a dose noted here that someone else had noted too: `given_by`, `given_at`.
  final Future<void> Function(Change change, Map<String, dynamic> tick) onTwice;

  /// Called for a change the server wants nothing of, now nor later.
  final Future<void> Function(Change change, Object error) onRefused;

  /// Called once some of what was waiting is dealt with: what is on screen is older.
  final VoidCallback onCaughtUp;

  /// How long someone looks at a form that is being saved before it is kept for later.
  final Duration patience;

  /// The same, for what is sent with nobody waiting.
  final Duration longest;

  Future<void>? _sending;

  /// What the server hasn't heard of.
  Future<List<Change>> waiting() async {
    final entries = await _entries();
    onCount(entries.length);
    return [for (final (_, change) in entries) change];
  }

  /// Makes [change] now, or as soon as possible. Only fails when the server refuses it.
  Future<Map<String, dynamic>?> save(Change change) async {
    if (userId() == null) return send(change);
    // Each in turn: it may be about something that wasn't sent yet.
    if (!isOffline() && (await _entries()).isEmpty) {
      try {
        final before = await send(change).timeout(patience);
        await onSent(change);
        return before;
      } catch (error) {
        if (!isUnreachable(error)) rethrow;
      }
    }
    await _keep(change);
    sendAll().ignore();
    return null;
  }

  /// Sends what is waiting, as far as the server can be reached.
  Future<void> sendAll() => _sending ??= _sendAll().whenComplete(() => _sending = null);

  /// Forgets it all.
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().where((key) => key.startsWith(_prefix)).toList()) {
      await prefs.remove(key);
    }
    onCount(0);
  }

  Future<void> _sendAll() async {
    final user = userId();
    var caughtUp = false;
    // Read again each time: more may have been noted since.
    while (user != null && userId() == user) {
      final entries = await _entries();
      if (entries.isEmpty) break;
      final (key, change) = entries.first;
      try {
        final tick = await send(change).timeout(longest);
        await onSent(change);
        // Unless it is this phone's own, of which the answer was lost, or was undone.
        if (tick != null &&
            tick['given_by'] != user &&
            !entries.skip(1).any((later) => _undoes(later.$2, change))) {
          await onTwice(change, tick);
        }
      } catch (error) {
        if (_isForLater(error)) break;
        await onRefused(change, error);
      }
      await (await SharedPreferences.getInstance()).remove(key);
      caughtUp = true;
    }
    onCount((await _entries()).length);
    if (caughtUp) onCaughtUp();
  }

  /// Whether the server may agree next time.
  static bool _isForLater(Object error) =>
      isUnreachable(error) ||
      error is AuthException ||
      // The session is being renewed.
      (error is PostgrestException && (error.code?.startsWith('PGRST3') ?? false));

  static bool _undoes(Change later, Change change) =>
      later.kind == ChangeKind.delete &&
      later.table == Change.dosesTable &&
      change.kind == ChangeKind.give &&
      change.match.entries.every((field) => later.match[field.key] == field.value);

  Future<void> _keep(Change change) async {
    final user = userId();
    if (user == null) return;
    final prefs = await SharedPreferences.getInstance();
    final entries = await _entries();
    // A key of its own for each: the widget may be noting something as well.
    final last = entries.isEmpty ? 0 : int.parse(entries.last.$1.split('/').last.split('-').first);
    final kept = entries.any((earlier) => _undoes(change, earlier.$2))
        ? change.onlyBy(user)
        : change.signed(user);
    await prefs.setString(
      '$_prefix$user/${'${last + 1}'.padLeft(8, '0')}-${change.id}',
      jsonEncode(kept.toJson()),
    );
    onCount(entries.length + 1);
  }

  /// By their keys, the first one noted first.
  Future<List<(String, Change)>> _entries() async {
    final user = userId();
    if (user == null) return const [];
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((key) => key.startsWith('$_prefix$user/')).toList()..sort();
    return [
      for (final key in keys)
        if (_decode(prefs.getString(key)) case final change?) (key, change),
    ];
  }

  static Change? _decode(String? text) {
    try {
      return text == null ? null : Change.fromJson(jsonDecode(text) as Map<String, dynamic>);
    } catch (error) {
      debugPrint('Unreadable change: $error');
      return null;
    }
  }
}
