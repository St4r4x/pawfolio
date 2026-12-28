import 'dart:math';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'inline_error.dart';
import 'page_column.dart';

/// A video, as large as it fits. A tap plays it, or stops it.
class VideoStage extends StatelessWidget {
  const VideoStage(this.player, {this.placeholder, this.onToggle, super.key});

  /// Null until there is something to play.
  final VideoPlayerController? player;

  /// What it looks like, shown until then.
  final Widget? placeholder;

  /// What to do when it is tapped, in place of [toggle].
  final VoidCallback? onToggle;

  /// Starts again from the beginning once it is over.
  static Future<void> toggle(VideoPlayerController player) async {
    final value = player.value;
    if (value.isPlaying) return player.pause();
    if (value.position >= value.duration) await player.seekTo(Duration.zero);
    await player.play();
  }

  @override
  Widget build(BuildContext context) {
    final player = this.player;
    if (player == null) return _waiting;
    return ValueListenableBuilder(
      valueListenable: player,
      builder: (context, value, _) {
        if (value.hasError) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: InlineError('Cette vidéo ne peut pas être lue ici.'),
            ),
          );
        }
        if (!value.isInitialized) return _waiting;
        return Center(
          child: Semantics(
            container: true,
            button: true,
            label: value.isPlaying ? 'Mettre la vidéo en pause' : 'Lire la vidéo',
            onTap: onToggle ?? () => toggle(player),
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onToggle ?? () => toggle(player),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: value.aspectRatio,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      VideoPlayer(player),
                      if (!value.isPlaying) const Center(child: PlayMark(size: 64)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget get _waiting => Stack(
    alignment: Alignment.center,
    children: [?placeholder, const CircularProgressIndicator(semanticsLabel: 'Ouverture')],
  );
}

/// A [video] and its [controls], which are next to it on a phone held sideways. Those scroll
/// rather than leave it no room.
class VideoLayout extends StatelessWidget {
  const VideoLayout({required this.video, required this.controls, super.key});

  final Widget video;
  final List<Widget> controls;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final controls = SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: this.controls),
          );
          return constraints.maxHeight < min(480, constraints.maxWidth)
              ? Row(
                  spacing: 16,
                  children: [Expanded(child: video), Expanded(child: controls)],
                )
              : Column(
                  spacing: 16,
                  children: [
                    Expanded(child: video),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: PageColumn.maxWidth,
                        maxHeight: constraints.maxHeight * 0.65,
                      ),
                      child: controls,
                    ),
                  ],
                );
        },
      ),
    ),
  );
}

/// Tells a video from a photo.
class PlayMark extends StatelessWidget {
  const PlayMark({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    // The same in light and dark: it is over a picture.
    decoration: const BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
    child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: size * 0.7),
  );
}

/// "0:07", as phones write it. To the nearest second: half a minute lasts 29.99 once cut.
String videoTime(Duration time) {
  final seconds = (time.inMilliseconds / 1000).round();
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}
