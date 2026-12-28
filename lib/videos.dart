import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import 'documents.dart';
import 'formatting.dart';
import 'video_details.dart';
import 'videos_io.dart' if (dart.library.js_interop) 'videos_web.dart' as platform;

/// How long a video can be. A limp or a cough shows in less, and everyone shares the same
/// room to keep them: see [videoBitRate].
const longestVideo = Duration(seconds: 30);

/// What its shorter side is brought down to, in pixels: enough to see how a paw is put down.
const videoSide = 540;

/// Bits per second. Half a minute weighs about 6 MB, sound included.
const videoBitRate = 1500000;

/// The shorter side of the picture shown in its place.
const videoPictureSide = 480;

/// A video that is ready to be played, to be closed once it no longer is.
typedef OpenVideo = ({VideoPlayerController player, void Function() close});

/// What the phone does with a video. It is told by where it is: a file, or an address that
/// only the page knows in a browser.
abstract interface class VideoTools {
  factory VideoTools.ofThisPhone() = platform.PhoneVideos;

  /// Fails when the phone can't read it.
  Future<Duration> lengthOf(String path);

  /// The [longestVideo] that follow [from], light enough to be sent. [onProgress] is told how
  /// much is done, from 0 to 1.
  Future<Uint8List> shrink(
    String path, {
    required Duration from,
    required ValueSetter<double> onProgress,
  });

  /// A JPEG of [video].
  Future<Uint8List> pictureOf(Uint8List video);

  /// Also takes the address of one that is on the server.
  OpenVideo open(String path);

  /// The same, for a video that isn't in a file.
  OpenVideo openBytes(Uint8List video);

  /// Throws away the copy at [path], made for Pawfolio when the video was chosen.
  Future<void> forget(String path);
}

/// The video at [path], [length] long, ready to be sent: the [longestVideo] that follow [from]
/// are kept. Throws a [RejectedDocument] when it can't be.
Future<PickedDocument> readyVideo(
  VideoTools tools,
  String path, {
  required Duration length,
  Duration from = Duration.zero,
  required ValueSetter<double> onProgress,
}) async {
  try {
    final video = withoutVideoDetails(
      await _light(tools, path, length: length, from: from, onProgress: onProgress),
    );
    if (video.length > maxDocumentBytes) throw _tooHeavy;
    Uint8List? picture;
    try {
      picture = await tools.pictureOf(video);
    } catch (error) {
      debugPrint('Could not draw a video: $error');
    }
    return PickedDocument(
      name: 'Vidéo du ${shortDate(DateTime.now())}',
      type: DocumentType.mp4,
      bytes: video,
      picture: picture,
    );
  } finally {
    await tools.forget(path);
  }
}

Future<Uint8List> _light(
  VideoTools tools,
  String path, {
  required Duration length,
  required Duration from,
  required ValueSetter<double> onProgress,
}) async {
  try {
    return await tools.shrink(path, from: from, onProgress: onProgress);
  } catch (error) {
    // An old browser, or a phone without what it takes. As it is, a short one may still do.
    debugPrint('Could not make a video lighter: $error');
    if (!canBeKeptWhole(length)) throw _tooHeavy;
    final file = XFile(path);
    if (await file.length() > maxDocumentBytes) throw _tooHeavy;
    final video = await file.readAsBytes();
    if (!isVideo(video)) throw const RejectedDocument('Cette vidéo ne peut pas être lue ici.');
    return video;
  }
}

/// Phones stop filming a little late.
bool canBeKeptWhole(Duration length) => length <= longestVideo + const Duration(seconds: 1);

const _tooHeavy = RejectedDocument(
  "Cette vidéo n'a pas pu être allégée. Essaie avec une vidéo de moins de 30 secondes et de "
  'moins de 10 Mo.',
);
