import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'export/share_file.dart';

/// Downloads a new version of the app, then opens Android's own installer on it.
/// Android only: the other side is MainActivity.kt.
class AppInstaller {
  AppInstaller({
    http.Client? client,
    this._cache = getTemporaryDirectory,
    this.timeout = const Duration(seconds: 30),
  }) : _client = client ?? http.Client();

  static const _channel = MethodChannel('pawfolio/updates');

  final http.Client _client;
  final Future<Directory> Function() _cache;

  /// How long the server may stay silent.
  final Duration timeout;

  /// The only folder that MainActivity shares with the installer.
  Future<Directory> get _folder async => Directory('${(await _cache()).path}/updates');

  /// Android asks for confirmation, and refuses a file signed with another key than
  /// the installed app. [onProgress] goes from 0 to 1.
  Future<void> install(Uri download, {required void Function(double) onProgress}) async {
    final file = File('${(await _folder).path}/${safeFileName(download.path)}');
    // There already when the user turned back at the last step, which happens the first
    // time: Android sends them to its settings to allow Pawfolio to install apps.
    if (!file.existsSync()) await _download(download, file, onProgress);
    await _channel.invokeMethod<void>('install', file.path);
  }

  Future<void> _download(Uri download, File file, void Function(double) onProgress) async {
    final response = await _client.send(http.Request('GET', download)).timeout(timeout);
    if (response.statusCode != 200) {
      throw http.ClientException('Status ${response.statusCode}', download);
    }
    await clear();
    // Under another name until it is complete.
    final partial = File('${file.path}.part');
    await partial.create(recursive: true);
    var received = 0;
    await response.stream
        .timeout(timeout)
        .map((bytes) {
          received += bytes.length;
          if (response.contentLength case final size?) onProgress(received / size);
          return bytes;
        })
        .pipe(partial.openWrite());
    await partial.rename(file.path);
  }

  /// Gives back the space of a version that is installed by now.
  Future<void> clear() async {
    final folder = await _folder;
    if (folder.existsSync()) await folder.delete(recursive: true);
  }
}
