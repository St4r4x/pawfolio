import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../error_message.dart';
import 'change.dart';
import 'pending_rows.dart';

typedef Rows = List<Map<String, dynamic>>;

/// Loads the rows that [fetch] asks the server for. [name] tells them apart from
/// all the others.
typedef LoadRows = Future<Rows> Function(String name, Future<Rows> Function() fetch);

/// Asks the server, and nothing else.
Future<Rows> loadFromServer(String name, Future<Rows> Function() fetch) => fetch();

const _prefix = 'offline_copy/';

/// Keeps the last answer to each request on the phone, to show it when the
/// server can't be reached: a vet's waiting room is often a basement. What was noted in the
/// meantime shows as well: see outbox.dart.
class OfflineCopies {
  OfflineCopies({
    required this.userId,
    required this.onLoaded,
    required this.onNewer,
    this.waiting = _nothing,
    this.longest = const Duration(seconds: 15),
    this.patience = const Duration(seconds: 3),
    this.impatience = const Duration(milliseconds: 500),
  });

  /// The signed-in user. Copies belong to an account.
  final String? Function() userId;

  /// Called with the date of the copy that was shown, or null when the server
  /// answered.
  final void Function(DateTime? copiedAt) onLoaded;

  /// Called when the server ends up answering, after all, something else than what
  /// is already shown.
  final VoidCallback onNewer;

  /// What the server hasn't heard of yet.
  final Future<List<Change>> Function() waiting;

  /// How long to wait before saying that the server can't be reached. The
  /// Supabase client itself insists for up to 45 seconds without a connection.
  final Duration longest;

  /// The same, when there is a copy to show instead, or once the server is known to
  /// be out of reach.
  final Duration patience;

  /// The same, when both are true. A page needs up to six lists.
  final Duration impatience;

  static Future<List<Change>> _nothing() async => const [];

  bool _offline = false;

  /// Whether the server was out of reach the last time.
  bool get isOffline => _offline;

  Future<Rows> load(String name, Future<Rows> Function() fetch) async {
    final user = userId();
    if (user == null) return fetch();
    final prefs = await SharedPreferences.getInstance();
    final key = '$_prefix$user/$name';
    final copy = _Copy.decode(prefs.getString(key));
    Future<Rows> shown(Rows rows) async => withPending(
      name,
      rows,
      await waiting(),
      copies: () => _rowsOf(prefs, user),
      now: DateTime.now(),
    );

    var gaveUp = false;
    final answer = fetch().then((rows) {
      // Signed out in the meantime: nothing may be left behind.
      if (userId() == user) {
        unawaited(prefs.setString(key, _Copy(DateTime.now(), rows).encode()));
      }
      _offline = false;
      onLoaded(null);
      if (gaveUp && jsonEncode(rows) != jsonEncode(copy?.rows)) onNewer();
      return rows;
    });
    try {
      return await shown(
        await answer.timeout(
          switch ((_offline, copy)) {
            (false, null) => longest,
            (true, null) || (false, _) => patience,
            (true, _) => impatience,
          },
        ),
      );
    } catch (error) {
      gaveUp = true;
      if (copy == null || !isUnreachable(error)) rethrow;
      _offline = true;
      onLoaded(copy.savedAt);
      return shown(copy.rows);
    }
  }

  /// Notes in the copies that the server has made [change]. The connection may be gone
  /// again before it is asked for them: a dose that was given would show as still to give.
  Future<void> made(Change change) async {
    final user = userId();
    if (user == null) return;
    final prefs = await SharedPreferences.getInstance();
    final copies = _rowsOf(prefs, user);
    for (final MapEntry(key: name, value: rows) in copies.entries) {
      final changed = withPending(
        name,
        rows,
        [change],
        copies: () => copies,
        now: DateTime.now(),
      );
      if (identical(changed, rows)) continue;
      final key = '$_prefix$user/$name';
      final copy = _Copy.decode(prefs.getString(key))!;
      await prefs.setString(key, _Copy(copy.savedAt, changed).encode());
    }
  }

  /// The record with this [id] in any of the copies of [table].
  Future<Map<String, dynamic>?> find(String table, Object? id) async {
    final user = userId();
    if (user == null || id == null) return null;
    final copies = _rowsOf(await SharedPreferences.getInstance(), user);
    return [
      for (final MapEntry(key: name, value: rows) in copies.entries)
        if (tableOf(name) == table) ...rows,
    ].where((row) => row['id'] == id).firstOrNull;
  }

  /// Every copy [user] has, by its name.
  Map<String, Rows> _rowsOf(SharedPreferences prefs, String user) => {
    for (final key in prefs.getKeys())
      if (key.startsWith('$_prefix$user/'))
        if (_Copy.decode(prefs.getString(key)) case final copy?)
          key.substring('$_prefix$user/'.length): copy.rows,
  };

  /// Forgets every copy, for whoever uses the phone next.
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().where((key) => key.startsWith(_prefix)).toList()) {
      await prefs.remove(key);
    }
    _offline = false;
    onLoaded(null);
  }
}

class _Copy {
  const _Copy(this.savedAt, this.rows);

  final DateTime savedAt;
  final Rows rows;

  static _Copy? decode(String? text) {
    if (text == null) return null;
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      return _Copy(
        DateTime.parse(json['saved_at'] as String),
        (json['rows'] as List<dynamic>).cast<Map<String, dynamic>>(),
      );
    } catch (error) {
      debugPrint('Unreadable copy: $error');
      return null;
    }
  }

  String encode() => jsonEncode({'saved_at': savedAt.toIso8601String(), 'rows': rows});
}
