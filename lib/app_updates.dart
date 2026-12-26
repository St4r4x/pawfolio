import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'whats_new.dart';

/// A newer version: where to download it, and what it brings, as far as is known.
typedef AppUpdate = ({Uri download, VersionNews about});

/// Finds the latest version that CI published on GitHub, see the release job in
/// .github/workflows/ci.yml.
class AppUpdates {
  AppUpdates({required this.repo, http.Client? client, this.timeout = const Duration(seconds: 6)})
    : _client = client ?? http.Client();

  /// "owner/name". Empty when the app comes from a store, which updates it.
  final String repo;
  final http.Client _client;
  final Duration timeout;

  /// The latest version when it is newer than [build], or null. Never throws:
  /// not knowing is no reason to bother anyone.
  Future<AppUpdate?> newerThan(int build) async {
    if (repo.isEmpty) return null;
    try {
      final response = await _client
          .get(Uri.https('api.github.com', '/repos/$repo/releases/latest'))
          .timeout(timeout);
      // 404 until a first version is published.
      if (response.statusCode != 200) return null;
      final release = jsonDecode(response.body) as Map<String, dynamic>;
      final tag = RegExp(r'^build-(\d+)$').firstMatch(release['tag_name'] as String);
      if (tag == null || int.parse(tag[1]!) <= build) return null;
      for (final file in release['assets'] as List<dynamic>) {
        if ((file['name'] as String).endsWith('.apk')) {
          return (
            download: Uri.parse(file['browser_download_url'] as String),
            about: (
              version: (release['name'] as String? ?? '').split(' ').last,
              news: parseNews(release['body'] as String? ?? ''),
            ),
          );
        }
      }
      return null;
    } catch (error) {
      debugPrint('Could not look for a new version: $error');
      return null;
    }
  }
}
