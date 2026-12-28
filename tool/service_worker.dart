import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Tells the web version's worker what the app is made of. To be run once it is built:
///
///     dart run tool/service_worker.dart build/web
void main(List<String> arguments) {
  final kept = fillWorker(Directory(arguments.isEmpty ? 'build/web' : arguments.single));
  stdout.writeln('$kept files to keep for when there is no connection.');
}

/// Returns how many files there are.
int fillWorker(Directory build) {
  const place = 'const FILES = {};';
  final file = File('${build.path}/$_worker');
  final worker = file.readAsStringSync();
  if (!worker.contains(place)) throw StateError('No place for the files in $_worker');
  final files = appFiles(build);
  file.writeAsStringSync(worker.replaceFirst(place, 'const FILES = ${jsonEncode(files)};'));
  return files.length;
}

const _worker = 'service_worker.js';

/// Every file the app needs to open, with its SHA-256.
Map<String, String> appFiles(Directory build) {
  final paths = [
    for (final entry in build.listSync(recursive: true))
      if (entry is File) entry.path.substring(build.path.length + 1).replaceAll(r'\', '/'),
  ];
  return {
    for (final path in paths..sort())
      if (_isNeeded(path))
        path: base64.encode(sha256.convert(File('${build.path}/$path').readAsBytesSync()).bytes),
  };
}

/// Whatever is left out is still there with a connection.
bool _isNeeded(String path) =>
    !path.endsWith(_worker) &&
    !path.startsWith('.') &&
    !path.endsWith('.symbols') &&
    !path.endsWith('.map') &&
    // Over a megabyte of licenses.
    path != 'assets/NOTICES' &&
    // For a video that is about to be sent, which takes a connection.
    !path.startsWith('videos/') &&
    // The only two engines that service_worker.js chooses from.
    (!path.startsWith('canvaskit/') ||
        RegExp(r'^canvaskit/(chromium/)?canvaskit\.(js|wasm)$').hasMatch(path));
