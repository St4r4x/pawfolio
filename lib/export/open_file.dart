import 'package:flutter/services.dart';

const _channel = MethodChannel('pawfolio/documents');

/// Opens the file at [path] in the app the user reads such files with, under [name].
/// False when the phone has none. Android only: the other side is MainActivity.kt.
Future<bool> openInReader(String path, {required String mimeType, required String name}) async =>
    await _channel.invokeMethod<bool>('open', {'path': path, 'type': mimeType, 'name': name}) ??
    false;
