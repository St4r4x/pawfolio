import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

const calendarsBucket = 'calendars';

/// The file behind the calendar a phone subscribes to. A calendar app can't sign in:
/// whoever has the link can read it, so its name can't be guessed.
abstract class CalendarRepository {
  /// Path of the user's calendar. Null when they have none.
  Future<String?> find();

  Future<String> create(String feed);

  Future<void> replace(String path, String feed);

  /// The calendar apps that follow it won't find anything any more.
  Future<void> delete(String path);

  /// Opens the calendar app of an iPhone or a Mac, which offers to subscribe.
  Uri link(String path);
}

class SupabaseCalendarRepository implements CalendarRepository {
  SupabaseCalendarRepository(this._client);

  final SupabaseClient _client;

  StorageFileApi get _files => _client.storage.from(calendarsBucket);

  @override
  Future<String?> find() async {
    final folder = _client.auth.currentUser!.id;
    final files = await _files.list(path: folder);
    final file = files.where((file) => file.name.endsWith('.ics')).firstOrNull;
    return file == null ? null : '$folder/${file.name}';
  }

  @override
  Future<String> create(String feed) async {
    final path = '${_client.auth.currentUser!.id}/${const Uuid().v4()}.ics';
    await replace(path, feed);
    return path;
  }

  @override
  Future<void> replace(String path, String feed) => _files.uploadBinary(
    path,
    utf8.encode(feed),
    fileOptions: const FileOptions(
      contentType: 'text/calendar',
      upsert: true,
      // Otherwise an hour, on top of the time the phone takes to ask again.
      cacheControl: '60',
    ),
  );

  @override
  Future<void> delete(String path) => _files.remove([path]);

  @override
  Uri link(String path) => Uri.parse(_files.getPublicUrl(path)).replace(scheme: 'webcal');
}
