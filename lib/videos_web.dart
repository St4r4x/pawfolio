import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';
import 'package:web/web.dart';

import 'videos.dart';

/// web/videos/videos.js. Times are in seconds.
extension type _Module(JSObject _) implements JSObject {
  external JSPromise<JSNumber> lengthOf(String address);

  external JSPromise<JSArrayBuffer> shrink(
    String address,
    double from,
    double length,
    int side,
    int bitRate,
    JSFunction onProgress,
  );

  external JSPromise<JSArrayBuffer> pictureOf(JSUint8Array video, int side);
}

class PhoneVideos implements VideoTools {
  PhoneVideos();

  Future<_Module>? _loading;

  Future<_Module> get _module async {
    try {
      return await (_loading ??= _load());
    } catch (_) {
      // Without a connection. To be tried again the next time.
      _loading = null;
      rethrow;
    }
  }

  static Future<_Module> _load() async =>
      _Module(await importModule('${document.baseURI}videos/videos.js'.toJS).toDart);

  static double _seconds(Duration duration) =>
      duration.inMicroseconds / Duration.microsecondsPerSecond;

  @override
  Future<Duration> lengthOf(String path) async {
    final seconds = (await (await _module).lengthOf(path).toDart).toDartDouble;
    return Duration(microseconds: (seconds * Duration.microsecondsPerSecond).round());
  }

  @override
  Future<Uint8List> shrink(
    String path, {
    required Duration from,
    required ValueSetter<double> onProgress,
  }) async {
    final video = await (await _module)
        .shrink(
          path,
          _seconds(from),
          _seconds(longestVideo),
          videoSide,
          videoBitRate,
          ((double done) => onProgress(done)).toJS,
        )
        .toDart;
    return video.toDart.asUint8List();
  }

  @override
  Future<Uint8List> pictureOf(Uint8List video) async =>
      (await (await _module).pictureOf(video.toJS, videoPictureSide).toDart).toDart.asUint8List();

  @override
  OpenVideo open(String path) {
    final player = VideoPlayerController.networkUrl(Uri.parse(path));
    return (player: player, close: player.dispose);
  }

  @override
  OpenVideo openBytes(Uint8List video) {
    final address = URL.createObjectURL(
      Blob([video.toJS].toJS, BlobPropertyBag(type: 'video/mp4')),
    );
    final (:player, :close) = open(address);
    return (
      player: player,
      close: () {
        close();
        URL.revokeObjectURL(address);
      },
    );
  }

  @override
  Future<void> forget(String path) async => URL.revokeObjectURL(path);
}
