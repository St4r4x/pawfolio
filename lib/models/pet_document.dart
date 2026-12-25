/// What a document can come with, by its name in the database.
enum DocumentSource {
  vaccination('vaccination'),
  treatment('treatment'),
  vetVisit('vet_visit'),
  journal('journal');

  const DocumentSource(this.json);

  final String json;

  static DocumentSource? fromJson(Object? json) =>
      values.where((source) => source.json == json).firstOrNull;
}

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

  /// What to call the file outside the app. Whoever receives it can't open it without its
  /// extension, which a renamed document or a photo doesn't have.
  String get fileName {
    final extension = path.substring(path.lastIndexOf('.'));
    return name.toLowerCase().endsWith(extension) ? name : '$name$extension';
  }

  factory PetDocument.fromJson(Map<String, dynamic> json) => PetDocument(
    id: json['id'] as String,
    petId: json['pet_id'] as String,
    name: json['name'] as String,
    path: json['path'] as String,
    mimeType: json['mime_type'] as String,
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    record: switch ((DocumentSource.fromJson(json['source']), json['record_id'])) {
      (final source?, final String id) => (source: source, id: id),
      _ => null,
    },
  );
}

/// The vaccination, treatment, visit or journal entry a document belongs to.
typedef DocumentRecord = ({DocumentSource source, String id});

/// "1 document", or null for none.
String? documentCountLabel(List<PetDocument> documents, DocumentRecord record) =>
    switch (documents.where((document) => document.record == record).length) {
      0 => null,
      1 => '1 document',
      final count => '$count documents',
    };
