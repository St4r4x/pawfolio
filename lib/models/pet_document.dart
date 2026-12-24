import '../reminders.dart';

/// A prescription, test result or any other paper, as a photo or a PDF.
class PetDocument {
  const PetDocument({
    required this.id,
    required this.petId,
    required this.name,
    required this.path,
    required this.mimeType,
    required this.createdAt,
    this.record,
  });

  final String id;
  final String petId;
  final String name;

  /// Where the file is, inside the documents bucket.
  final String path;
  final String mimeType;
  final DateTime createdAt;

  /// What it came with, if anything. That record may be gone since: documents
  /// are kept when it is deleted.
  final DocumentRecord? record;

  bool get isImage => mimeType.startsWith('image/');

  factory PetDocument.fromJson(Map<String, dynamic> json) => PetDocument(
    id: json['id'] as String,
    petId: json['pet_id'] as String,
    name: json['name'] as String,
    path: json['path'] as String,
    mimeType: json['mime_type'] as String,
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    record: switch ((ReminderSource.fromJson(json['source']), json['record_id'])) {
      (final source?, final String id) => (source: source, id: id),
      _ => null,
    },
  );
}

/// The vaccination, treatment or visit a document belongs to.
typedef DocumentRecord = ({ReminderSource source, String id});

/// "1 document", or null for none.
String? documentCountLabel(List<PetDocument> documents, DocumentRecord record) =>
    switch (documents.where((document) => document.record == record).length) {
      0 => null,
      1 => '1 document',
      final count => '$count documents',
    };
