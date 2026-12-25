import 'package:pawfolio/repositories/calendar_repository.dart';

/// Keeps the user's calendar in memory.
class FakeCalendar implements CalendarRepository {
  FakeCalendar({this.path});

  String? path;

  /// Every version of the file.
  final feeds = <String>[];

  @override
  Future<String?> find() async => path;

  @override
  Future<String> create(String feed) async {
    feeds.add(feed);
    return path = 'u1/secret.ics';
  }

  @override
  Future<void> replace(String path, String feed) async => feeds.add(feed);

  @override
  Future<void> delete(String path) async => this.path = null;

  @override
  Uri link(String path) => Uri.parse('webcal://pawfolio.example/$path');
}
