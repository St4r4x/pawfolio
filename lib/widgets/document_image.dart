import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A photo of the documents bucket, from the phone when it is there.
@immutable
class DocumentImage extends ImageProvider<DocumentImage> {
  const DocumentImage(this.path, this._download);

  final String path;
  final Future<Uint8List> Function(String path) _download;

  @override
  Future<DocumentImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(DocumentImage key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(decode), scale: 1, debugLabel: path);

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    try {
      return await decode(await ui.ImmutableBuffer.fromUint8List(await _download(path)));
    } catch (_) {
      // To be tried again the next time it is shown, once it is no longer being added.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is DocumentImage && other.path == path;

  @override
  int get hashCode => path.hashCode;
}
