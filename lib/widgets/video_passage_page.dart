import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/videos_provider.dart';
import '../videos.dart';
import 'video_stage.dart';

/// Asks which [longestVideo] to keep of the video at [path], too long at [length]. Returns
/// where they start, or null when the user would rather not.
Future<Duration?> choosePassage(
  BuildContext context, {
  required String path,
  required Duration length,
}) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<Duration>(builder: (_) => VideoPassagePage(path: path, length: length)),
);

class VideoPassagePage extends ConsumerStatefulWidget {
  const VideoPassagePage({required this.path, required this.length, super.key});

  final String path;
  final Duration length;

  @override
  ConsumerState<VideoPassagePage> createState() => _VideoPassagePageState();
}

class _VideoPassagePageState extends ConsumerState<VideoPassagePage> {
  late final OpenVideo _video = ref.read(videoToolsProvider).open(widget.path);
  Duration _from = Duration.zero;

  /// Without a way to play it, the passage can still be chosen.
  bool _isReadable = true;

  /// Asking for the next place before the last one is there would leave the picture behind.
  bool _isSeeking = false;

  Duration get _until => _from + longestVideo;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    try {
      await _video.player.initialize();
      if (!mounted) return;
      _video.player.addListener(_stayInside);
      setState(() {});
    } catch (error) {
      debugPrint('Could not play a video: $error');
      if (mounted) setState(() => _isReadable = false);
    }
  }

  @override
  void dispose() {
    _video.close();
    super.dispose();
  }

  /// Only plays what would be kept.
  void _stayInside() {
    final value = _video.player.value;
    if (!value.isPlaying || value.position < _until) return;
    unawaited(_video.player.pause());
    unawaited(_show(_from));
  }

  Future<void> _show(Duration at) async {
    if (_isSeeking) return;
    _isSeeking = true;
    try {
      await _video.player.seekTo(at);
    } finally {
      _isSeeking = false;
    }
    // Moved further in the meantime.
    if (mounted && at != _from) await _show(_from);
  }

  void _move(double from) {
    setState(() => _from = Duration(milliseconds: from.round()));
    if (!_isReadable) return;
    if (_video.player.value.isPlaying) unawaited(_video.player.pause());
    unawaited(_show(_from));
  }

  Future<void> _toggle() async {
    final value = _video.player.value;
    if (value.isPlaying) return _video.player.pause();
    if (value.position < _from || value.position >= _until) await _video.player.seekTo(_from);
    await _video.player.play();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final passage = 'De ${videoTime(_from)} à ${videoTime(_until)}';
    return Scaffold(
      appBar: AppBar(title: const Text('Choisir un passage')),
      body: VideoLayout(
        video: _isReadable
            ? VideoStage(
                _video.player.value.isInitialized ? _video.player : null,
                onToggle: _toggle,
              )
            : const Center(child: Icon(Icons.videocam_off_outlined, size: 64)),
        controls: [
          Text(
            'Ta vidéo dure ${videoTime(widget.length)}. Pawfolio en garde '
            '${longestVideo.inSeconds} secondes : fais glisser pour choisir lesquelles.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 16),
          Text(passage, style: text.titleMedium),
          Slider(
            value: _from.inMilliseconds.toDouble(),
            max: (widget.length - longestVideo).inMilliseconds.toDouble(),
            semanticFormatterCallback: (_) => passage,
            onChanged: _move,
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_from),
            child: const Text('Garder ce passage'),
          ),
        ],
      ),
    );
  }
}
