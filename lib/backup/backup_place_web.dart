import 'package:archive/archive.dart';
import 'package:file_selector/file_selector.dart';

import '../export/share_file.dart';
import 'backup_place.dart';

/// In memory: a browser has nowhere else to put it.
class PhonePlace implements BackupPlace {
  OutputMemoryStream? _written;

  @override
  Future<OutputStream> create() async => _written = OutputMemoryStream();

  @override
  Future<bool> handOver(String name) async {
    await shareFile(_written!.getBytes(), 'application/zip', name);
    return true;
  }

  @override
  Future<InputStream?> pick() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'ZIP', extensions: ['zip'], mimeTypes: ['application/zip']),
      ],
    );
    return file == null ? null : InputMemoryStream(await file.readAsBytes());
  }

  @override
  Future<void> clear() async => _written = null;
}
