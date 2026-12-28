import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/documents.dart';
import 'package:pawfolio/error_message.dart';
import 'package:pawfolio/models/pet_document.dart';

void main() {
  test('the type of a file comes from its content, not its name', () {
    expect(
      DocumentType.of(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0])),
      DocumentType.jpeg,
    );
    expect(
      DocumentType.of(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0])),
      DocumentType.png,
    );
    expect(DocumentType.of(utf8.encode('\n%PDF-1.4')), DocumentType.pdf);
    expect(DocumentType.of(utf8.encode('<html>')), isNull);
    expect(DocumentType.of(Uint8List(0)), isNull);
  });

  test('a file that cannot be sent is refused, saying why', () {
    String refusal(Uint8List bytes) {
      try {
        PickedDocument.check('virus.pdf', bytes);
      } catch (error) {
        return errorMessage(error);
      }
      return 'accepted';
    }

    expect(refusal(utf8.encode('MZ…')), 'Seuls les photos et les PDF sont acceptés.');
    final pdf = Uint8List(maxDocumentBytes + 1)..setAll(0, utf8.encode('%PDF-1.4'));
    expect(refusal(pdf), contains('10 Mo'));
    expect(refusal(Uint8List.sublistView(pdf, 0, maxDocumentBytes)), 'accepted');
  });

  test('documents are counted per record', () {
    PetDocument document(DocumentRecord? record) => PetDocument(
      id: '',
      petId: 'p1',
      name: '',
      path: '',
      mimeType: 'application/pdf',
      createdAt: DateTime(2026),
      record: record,
    );
    const vaccination = (source: DocumentSource.vaccination, id: '1');
    const visit = (source: DocumentSource.vetVisit, id: '1');
    final documents = [document(vaccination), document(visit), document(visit), document(null)];

    expect(documentCountLabel(documents, vaccination), '1 document');
    expect(documentCountLabel(documents, visit), '2 documents');
    expect(documentCountLabel(documents, (source: DocumentSource.treatment, id: '1')), isNull);
  });

  test('a row of the database becomes a document', () {
    final row = {
      'id': 'd1',
      'pet_id': 'p1',
      'source': 'vet_visit',
      'record_id': 'r1',
      'name': 'Radio',
      'path': 'u1/p1/d1.jpg',
      'mime_type': 'image/jpeg',
      'created_at': '2026-12-24T10:00:00Z',
    };
    final document = PetDocument.fromJson(row);
    expect(document.kind, DocumentKind.photo);
    expect(document.picture, 'u1/p1/d1.jpg');
    expect(document.record, (source: DocumentSource.vetVisit, id: 'r1'));
    expect(
      PetDocument.fromJson({...row, 'source': null, 'record_id': null}).record,
      isNull,
    );

    final video = PetDocument.fromJson({
      ...row,
      'name': 'Vidéo du 24 déc. 2026',
      'path': 'u1/p1/d1.mp4',
      'mime_type': 'video/mp4',
    });
    expect(video.kind, DocumentKind.video);
    expect(video.picture, 'u1/p1/d1.jpg');
    // Without the full stop of a date passing for the start of an extension.
    expect(video.fileName, 'Vidéo du 24 déc. 2026.mp4');

    final pdf = PetDocument.fromJson({
      ...row,
      'path': 'u1/p1/d1.pdf',
      'mime_type': 'application/pdf',
    });
    expect(pdf.kind, DocumentKind.pdf);
    expect(pdf.picture, isNull);
  });
}
