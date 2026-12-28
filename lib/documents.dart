import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

/// What a file is to whoever looks at it.
enum DocumentKind {
  photo,
  video,
  pdf;

  static DocumentKind of(String mimeType) => switch (mimeType.split('/').first) {
    'image' => photo,
    'video' => video,
    _ => pdf,
  };
}

/// The files the documents bucket accepts, see supabase/migrations.
enum DocumentType {
  jpeg('image/jpeg', 'jpg'),
  png('image/png', 'png'),
  pdf('application/pdf', 'pdf'),

  /// Never told from a file that is chosen: a video is made ready first, see videos.dart.
  mp4('video/mp4', 'mp4');

  const DocumentType(this.mimeType, this.extension);

  final String mimeType;
  final String extension;

  DocumentKind get kind => DocumentKind.of(mimeType);

  /// Told from the content: Android often gives no type for a photo, and a file
  /// can be named anything. Null when it is none of these.
  static DocumentType? of(Uint8List bytes) {
    if (bytes.length > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return jpeg;
    if (bytes.length > 8 && listEquals(bytes.sublist(0, 4), const [0x89, 0x50, 0x4E, 0x47])) {
      return png;
    }
    // Readers accept a few stray bytes before the header, and so do we.
    final start = latin1.decode(bytes.sublist(0, min(bytes.length, 1024)));
    return start.contains('%PDF-') ? pdf : null;
  }
}

/// The largest file the documents bucket accepts.
const maxDocumentBytes = 10 * 1024 * 1024;

/// A file chosen on the phone, not sent yet.
class PickedDocument {
  const PickedDocument({
    required this.name,
    required this.type,
    required this.bytes,
    this.picture,
  });

  /// Throws a [RejectedDocument] when the file can't be sent.
  factory PickedDocument.check(String name, Uint8List bytes) {
    final type = DocumentType.of(bytes);
    if (type == null) throw const RejectedDocument('Seuls les photos et les PDF sont acceptés.');
    if (bytes.length > maxDocumentBytes) {
      throw const RejectedDocument('Ce fichier dépasse 10 Mo. Essaie avec un fichier plus léger.');
    }
    return PickedDocument(name: name, type: type, bytes: bytes);
  }

  final String name;
  final DocumentType type;
  final Uint8List bytes;

  /// What a video looks like, as a JPEG. Null when it couldn't be drawn.
  final Uint8List? picture;

  PickedDocument named(String name) =>
      PickedDocument(name: name, type: type, bytes: bytes, picture: picture);

  DocumentKind get kind => type.kind;
}

/// Why a file was refused, in words meant for the user.
class RejectedDocument implements Exception {
  const RejectedDocument(this.message);

  final String message;
}
