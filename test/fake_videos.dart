import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:pawfolio/videos.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// The start of any MP4 file.
final mp4 = Uint8List.fromList([0, 0, 0, 16, ...'ftypisom'.codeUnits, 0, 0, 0, 0]);

/// Videos that a phone would have, by their path.
class FakeVideos implements VideoTools {
  final lengths = <String, Duration>{};

  /// Where the passage that was kept started.
  final shrunk = <(String, Duration)>[];
  final forgotten = <String>[];
  Object? shrinkFailure;
  Object? pictureFailure;

  /// Set to have it take some time.
  Completer<void>? shrinking;

  @override
  Future<Duration> lengthOf(String path) async =>
      lengths[path] ?? (throw const FormatException('Not a video'));

  @override
  Future<Uint8List> shrink(
    String path, {
    required Duration from,
    required ValueSetter<double> onProgress,
  }) async {
    if (shrinking case final shrinking?) {
      onProgress(0.427);
      await shrinking.future;
    }
    if (shrinkFailure case final failure?) throw failure;
    shrunk.add((path, from));
    return mp4;
  }

  @override
  Future<Uint8List> pictureOf(Uint8List video) async {
    if (pictureFailure case final failure?) throw failure;
    return Uint8List.fromList([0xFF, 0xD8, 0xFF]);
  }

  @override
  OpenVideo open(String path) {
    final player = VideoPlayerController.networkUrl(Uri.parse(path));
    return (player: player, close: player.dispose);
  }

  @override
  OpenVideo openBytes(Uint8List video) => throw UnimplementedError();

  @override
  Future<void> forget(String path) async => forgotten.add(path);
}

/// Plays videos without showing anything, and remembers what it was asked.
class FakePlayer extends VideoPlayerPlatform {
  FakePlayer({
    this.length = const Duration(seconds: 20),
    this.view = const ColoredBox(color: Color(0xFF445566)),
  });

  final Duration length;

  /// What is seen of them.
  final Widget view;

  /// Whether it fails to read them.
  bool fails = false;
  final done = <String>[];
  var position = Duration.zero;
  late StreamController<VideoEvent> _events;

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    done.add('open ${options.dataSource.uri}');
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) {
    // A test ends before the rest of what closing a video does.
    _events = StreamController(onCancel: () => done.add('close'));
    if (fails) {
      _events.addError(PlatformException(code: 'VideoError', message: 'Unknown format'));
    } else {
      _events.add(
        VideoEvent(
          eventType: VideoEventType.initialized,
          size: const Size(540, 960),
          duration: length,
        ),
      );
    }
    return _events.stream;
  }

  /// As the phone does once the video is over.
  void end() => _events.add(VideoEvent(eventType: VideoEventType.completed));

  @override
  Future<void> dispose(int playerId) async {}

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> play(int playerId) async => done.add('play');

  @override
  Future<void> pause(int playerId) async => done.add('pause');

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async => done.add('speed $speed');

  @override
  Future<void> seekTo(int playerId, Duration position) async {
    this.position = position;
    done.add('seek ${position.inSeconds}');
  }

  @override
  Future<Duration> getPosition(int playerId) async => position;

  @override
  Widget buildViewWithOptions(VideoViewOptions options) => view;
}
