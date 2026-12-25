import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../date_only.dart';
import 'pdf_fonts.dart';
import 'pet_export_data.dart';

Future<Uint8List> buildPetExportPdf(PetExportData data) async {
  final PdfFonts(:text, :bold, :clean) = await PdfFonts.load();
  final pet = data.pet;
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: text, bold: bold));
  pw.Widget section(String title, List<String> headers, List<List<String>> rows) =>
      _section(title, headers, [
        for (final row in rows) [for (final cell in row) clean(cell)],
      ]);

  doc.addPage(
    pw.MultiPage(
      build: (context) => [
        pw.Header(text: clean(pet.name)),
        for (final line in identityLines(pet)) pw.Text(clean(line)),
        section(
          'Vaccinations',
          ['Nom', 'Fait le', 'Rappel', 'Notes'],
          [for (final v in data.vaccinations) vaccinationFields(v)],
        ),
        section(
          'Traitements',
          ['Nom', 'Donné le', 'Rappel', 'Notes'],
          [for (final t in data.treatments) treatmentFields(t)],
        ),
        section(
          'Poids',
          ['Poids', 'Le'],
          [for (final w in data.weightEntries) ['${w.weightKg} kg', dateOnly(w.recordedAt)]],
        ),
        section(
          'Rendez-vous vétérinaires',
          ['Motif', 'Le', 'Notes'],
          [for (final v in data.vetVisits) [v.reason, visitDate(v), v.notes ?? '']],
        ),
      ],
    ),
  );

  return doc.save();
}

// Of what people write, which takes what the others leave. Otherwise long notes
// would squeeze names and dates until they break in the middle of a word.
const _columnWidths = {
  'Nom': pw.FlexColumnWidth(2),
  'Motif': pw.FlexColumnWidth(2),
  'Notes': pw.FlexColumnWidth(3),
};

pw.Widget _section(String title, List<String> headers, List<List<String>> rows) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(top: 16),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(title, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
        pw.SizedBox(height: 4),
        rows.isEmpty
            ? pw.Text('Aucune donnée.')
            : pw.TableHelper.fromTextArray(
                headers: headers,
                data: rows,
                columnWidths: {
                  for (final (index, header) in headers.indexed) index: ?_columnWidths[header],
                },
                cellStyle: const pw.TextStyle(fontSize: 10),
              ),
      ],
    ),
  );
}
