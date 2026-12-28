import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../error_message.dart';
import '../models/pet_document.dart';
import '../providers/documents_provider.dart';
import '../providers/videos_provider.dart';
import '../videos.dart';
import 'choice_chips.dart';
import 'document_image.dart';
import 'inline_error.dart';
import 'share_document_button.dart';
import 'video_stage.dart';

/// A video, which can be slowed down: what is wrong with a step is over in a moment.
class VideoPage extends ConsumerStatefulWidget {
  const VideoPage(this.document, {super.key});

  final PetDocument document;

  @override
  ConsumerState<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends ConsumerState<VideoPage> {
  OpenVideo? _video;
  String? _error;

  /// Out of a hundred.
  int _speed = 100;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    OpenVideo? video;
    try {
      video = await ref.read(videoOpenerProvider)(widget.document);
      await video.player.initialize();
      if (!mounted) return video.close();
      setState(() => _video = video);
    } catch (error) {
      debugPrint('Could not open a video: $error');
      video?.close();
      if (!mounted) return;
      // The player says why in words of its own.
      final message = video == null
          ? errorMessage(error)
          : 'Cette vidéo ne peut pas être lue ici. Tu peux la partager vers une autre app.';
      setState(() => _error = message);
    }
  }

  @override
  void dispose() {
    _video?.close();
    super.dispose();
  }

  void _setSpeed(int speed) {
    setState(() => _speed = speed);
    unawaited(_video?.player.setPlaybackSpeed(speed / 100));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.document.name),
      actions: [ShareDocumentButton(widget.document), const SizedBox(width: 8)],
    ),
    body: _error != null
        ? Center(
            child: Padding(padding: const EdgeInsets.all(24), child: InlineError(_error!)),
          )
        : VideoLayout(
            video: VideoStage(
              _video?.player,
              placeholder: Image(
                image: DocumentImage(
                  widget.document.picture!,
                  ref.watch(documentsRepositoryProvider).download,
                ),
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            controls: [
              if (_video case (:final player, close: _)) ...[
                _Progress(player),
                ChoiceChips(
                  options: const {100: 'Normal', 50: 'Lent', 25: 'Très lent'},
                  value: _speed,
                  onChanged: _setSpeed,
                ),
              ],
            ],
          ),
  );
}

/// How far along it is, and the way to anywhere else in it.
class _Progress extends StatelessWidget {
  const _Progress(this.player);

  final VideoPlayerController player;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: player,
    builder: (context, value, _) {
      final length = value.duration.inMilliseconds.toDouble();
      final position = min(value.position.inMilliseconds.toDouble(), length);
      final text = Theme.of(context).textTheme.bodySmall!.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      );
      return Row(
        children: [
          IconButton(
            icon: Icon(value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
            tooltip: value.isPlaying ? 'Pause' : 'Lecture',
            onPressed: () => VideoStage.toggle(player),
          ),
          Expanded(
            child: Slider(
              value: position,
              max: max(length, 1),
              semanticFormatterCallback: (position) =>
                  videoTime(Duration(milliseconds: position.round())),
              onChanged: (position) => player.seekTo(Duration(milliseconds: position.round())),
            ),
          ),
          Text('${videoTime(value.position)} / ${videoTime(value.duration)}', style: text),
        ],
      );
    },
  );
}
