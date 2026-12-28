import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import 'package:video_player/video_player.dart';

import 'videos.dart';

/// The other side is Videos.kt.
const _channel = MethodChannel('pawfolio/videos');

class PhoneVideos implements VideoTools {
  PhoneVideos();

  @override
  Future<Duration> lengthOf(String path) async =>
      Duration(milliseconds: (await _channel.invokeMethod<int>('length', path))!);

  @override
  Future<Uint8List> shrink(String path, {required Duration from}) async {
    final to = File('${(await getTemporaryDirectory()).path}/${const Uuid().v4()}.mp4');
    try {
      await _channel.invokeMethod<void>('shrink', {
        'from': path,
        'to': to.path,
        'start': from.inMilliseconds,
        'length': longestVideo.inMilliseconds,
        'side': videoSide,
        'bitRate': videoBitRate,
      });
      return await to.readAsBytes();
    } finally {
      if (await to.exists()) await to.delete();
    }
  }

  @override
  Future<Uint8List> pictureOf(Uint8List video) async => (await _channel.invokeMethod<Uint8List>(
    'picture',
    {'video': video, 'side': videoPictureSide},
  ))!;

  @override
  OpenVideo open(String path) {
    final player = path.startsWith('http')
        ? VideoPlayerController.networkUrl(Uri.parse(path))
        : VideoPlayerController.file(File(path));
    return (player: player, close: player.dispose);
  }

  @override
  OpenVideo openBytes(Uint8List video) => throw UnsupportedError('A video is always in a file');

  /// Whatever is chosen or filmed is first copied to the app's own cache, where it would stay:
  /// a minute can weigh over a hundred megabytes.
  @override
  Future<void> forget(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}
