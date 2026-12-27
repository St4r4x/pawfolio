import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'backup.dart';
import 'backup_place.dart';

/// In a folder of the app's cache, until the user has said where it goes.
class PhonePlace implements BackupPlace {
  PhonePlace({this._cache = getTemporaryDirectory});

  final Future<Directory> Function() _cache;

  /// The other side is Backups.kt: a backup may be too big for a phone's memory, where the
  /// usual plugins would put it.
  static const _channel = MethodChannel('pawfolio/backups');

  Future<Directory> get _folder async => Directory('${(await _cache()).path}/backups');

  Future<String> _path(String name) async {
    final folder = await _folder;
    await folder.create(recursive: true);
    return '${folder.path}/$name';
  }

  Future<String> get _written => _path('written.zip');
  Future<String> get _chosen => _path('chosen.zip');

  @override
  Future<OutputStream> create() async => OutputFileStream(await _written);

  @override
  Future<bool> handOver(String name) async => _ask('save', {'from': await _written, 'name': name});

  @override
  Future<InputStream?> pick() async {
    final path = await _chosen;
    return await _ask('pick', {'to': path}) ? InputFileStream(path) : null;
  }

  Future<bool> _ask(String method, Map<String, String> arguments) async {
    try {
      return await _channel.invokeMethod<bool>(method, arguments) ?? false;
    } on PlatformException catch (error) {
      debugPrint('$error');
      throw RejectedBackup(switch (method) {
        'save' =>
          "Le fichier n'a pas pu être enregistré à cet endroit. Vérifie qu'il y reste de la "
              'place, ou choisis-en un autre.',
        _ => "Ce fichier n'a pas pu être lu. Vérifie qu'il est bien sur ce téléphone, puis réessaie.",
      });
    }
  }

  @override
  Future<void> clear() async {
    final folder = await _folder;
    if (await folder.exists()) await folder.delete(recursive: true);
  }
}
