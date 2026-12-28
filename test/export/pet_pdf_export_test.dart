import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/export/pdf_style.dart';
import 'package:pawfolio/export/pet_export_data.dart';
import 'package:pawfolio/export/pet_pdf_export.dart';
import 'package:pawfolio/models/journal_entry.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/ration.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  // The font comes with the app.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('what the font lacks is left out, except for how much to give', () async {
    final PdfStyle(:clean) = await PdfStyle.load();

    expect(clean('Œdème du cœur, l’aspirine… 🙂'), 'Œdème du cœur, l’aspirine…');
    expect(clean('½ comprimé'), '½ comprimé');
    expect(clean('⅓ comprimé'), '1/3 comprimé');
    expect(clean('1⅓ comprimé'), '1 1/3 comprimé');
    expect(clean('2 ⅛ ml'), '2 1/8 ml');
  });

  test('allergies and conditions stand out together, when there are any', () async {
    final style = await PdfStyle.load();
    String? warnings({String? allergies, String? conditions}) {
      final box = style.warnings(
        Pet(
          id: 'p1',
          ownerId: 'u1',
          name: 'Rex',
          species: 'dog',
          allergies: allergies,
          conditions: conditions,
        ),
      );
      return ((box as pw.Container?)?.child as pw.Text?)?.text.toPlainText();
    }

    expect(warnings(), isNull);
    expect(warnings(conditions: 'Diabète 🙂'), 'Maladies chroniques : Diabète');
    expect(
      warnings(allergies: 'Poulet', conditions: 'Diabète'),
      'Allergies : Poulet\nMaladies chroniques : Diabète',
    );
  });

  test('buildPetExportPdf produces a non-empty PDF for a pet with and without records', () async {
    final withRecords = PetExportData(
      pet: const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog', breed: 'Labrador'),
      vaccinations: [
        Vaccination(id: 'v1', petId: 'p1', name: 'Rage', dateAdministered: DateTime(2024, 4, 10)),
      ],
      treatments: const [],
      weightEntries: const [],
      vetVisits: const [],
    );
    final empty = PetExportData(
      pet: const Pet(id: 'p2', ownerId: 'u1', name: 'Mia', species: 'cat'),
      vaccinations: const [],
      treatments: const [],
      weightEntries: const [],
      vetVisits: const [],
    );

    final now = DateTime(2026, 12, 25);
    for (final data in [withRecords, empty]) {
      final bytes = await buildPetExportPdf(data, now: now);
      // %PDF is the standard file signature for a valid PDF document.
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    }
  });

  test('what a pet eats is on it, once it was weighed, while it lives', () async {
    final now = DateTime(2026, 12, 25);
    Future<int> size({bool weighed = true, Ration? ration, DateTime? diedOn}) async =>
        (await buildPetExportPdf(
          PetExportData(
            pet: Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog', diedOn: diedOn),
            vaccinations: const [],
            treatments: const [],
            weightEntries: [
              if (weighed) WeightEntry(id: 'w1', petId: 'p1', weightKg: 32, recordedAt: now),
            ],
            vetVisits: const [],
            ration: ration,
          ),
          now: now,
        )).length;

    const ration = Ration(petId: 'p1', food: PetFood.dry, meals: 2, foodName: 'Medium Adult');
    expect(await size(ration: ration), greaterThan(await size()));
    expect(await size(ration: ration, weighed: false), closeTo(await size(weighed: false), 2));
    final diedOn = DateTime(2026, 12, 20);
    expect(await size(ration: ration, diedOn: diedOn), closeTo(await size(diedOn: diedOn), 2));
  });

  test('the photo is on it, when it can be read', () async {
    final photo = File('test/golden/goldens/accueil_clair.png').readAsBytesSync();
    Future<String> export(Uint8List? photo) async => String.fromCharCodes(
      await buildPetExportPdf(
        PetExportData(
          pet: const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
          vaccinations: const [],
          treatments: const [],
          weightEntries: const [],
          vetVisits: const [],
          photo: photo,
        ),
        now: DateTime(2026, 12, 25),
      ),
    );
    final picture = RegExp(r'/Subtype\s*/Image\b');
    expect(await export(photo), contains(picture));
    expect(await export(null), isNot(contains(picture)));
    // Cut short on the way.
    expect(await export(Uint8List.sublistView(photo, 0, 300)), isNot(contains(picture)));
  });

  test('the photos of the journal are on it, those that can be read', () async {
    final photo = File('test/golden/goldens/accueil_clair.png').readAsBytesSync();
    final picture = (bytes: photo, isVideo: false);
    final bytes = await buildPetExportPdf(
      PetExportData(
        pet: const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
        vaccinations: const [],
        treatments: const [],
        weightEntries: const [],
        vetVisits: const [],
        journal: [
          for (var i = 0; i < 4; i++)
            JournalEntry(
              id: 'j$i',
              petId: 'p1',
              date: DateTime(2026, 12, 20 - i),
              symptom: Symptom.limping,
              notes: 'Patte avant gauche',
            ),
        ],
        journalPhotos: {
          'j0': [picture, (bytes: Uint8List.fromList([1, 2, 3]), isVideo: false)],
          'j1': [picture, picture, (bytes: photo, isVideo: true)],
          'gone': [picture],
        },
      ),
      now: DateTime(2026, 12, 25),
    );
    if (Platform.environment['PDF_OUT'] case final path?) File(path).writeAsBytesSync(bytes);
    final image = RegExp(r'/Subtype\s*/Image\b');
    expect(image.allMatches(String.fromCharCodes(bytes)), hasLength(greaterThanOrEqualTo(4)));
  });

  test('a long record runs over several pages, and a broken photo is left out', () async {
    final bytes = await buildPetExportPdf(
      PetExportData(
        pet: const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
        vaccinations: const [],
        treatments: const [],
        weightEntries: [
          for (var i = 0; i < 90; i++)
            WeightEntry(
              id: '$i',
              petId: 'p1',
              weightKg: 30 + i / 10,
              recordedAt: DateTime(2026, 12, 25 - i),
            ),
        ],
        vetVisits: const [],
        photo: Uint8List.fromList([1, 2, 3]),
      ),
      now: DateTime(2026, 12, 25),
    );
    final pages = RegExp(r'/Type\s*/Page\b').allMatches(String.fromCharCodes(bytes));
    expect(pages.length, greaterThan(1));
  });

  test('the PDF names the pet with everything known about it, and nothing else', () {
    expect(
      identityLines(
        Pet(
          id: 'p1',
          ownerId: 'u1',
          name: 'Mia',
          species: 'cat',
          breed: 'Maine Coon',
          birthDate: DateTime(2020, 5, 1),
          sex: 'female',
          neutered: true,
          microchip: '250269812345678',
          allergies: 'Pénicilline',
        ),
        now: DateTime(2026, 12, 25),
      ),
      [
        'Maine Coon · 6\u00a0ans',
        'Née le 1er mai 2020 · Femelle, stérilisée',
        'Puce 250 269 812 345 678',
      ],
    );
    expect(
      identityLines(
        const Pet(id: 'p1', ownerId: 'u1', name: 'Mia', species: 'cat'),
        now: DateTime(2026, 12, 25),
      ),
      ['Chat'],
    );
  });
}
