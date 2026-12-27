import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../pet_tag.dart';
import 'pdf_style.dart';

const _mm = PdfPageFormat.mm;

/// Tags to cut out, both sides of each, at the size of those there are in shops.
Future<Uint8List> buildTagPdf({
  required String petName,
  required String phone,
  required String link,
  required DateTime now,
}) async {
  final style = await PdfStyle.load();
  final PdfStyle(:bold, :title, :clean) = style;
  final code = TagCode(link);

  pw.Widget disc(int size, pw.Widget child) => pw.Container(
    width: size * _mm,
    height: size * _mm,
    alignment: pw.Alignment.center,
    decoration: pw.BoxDecoration(
      shape: pw.BoxShape.circle,
      border: pw.Border.all(color: pdfMuted, width: 0.4),
    ),
    child: child,
  );

  pw.Widget front(int size) => disc(
    size,
    pw.SizedBox(
      width: size * _mm * 0.78,
      height: size * _mm * 0.46,
      child: pw.FittedBox(
        child: pw.Column(
          children: [
            pw.Text(clean(petName), style: pw.TextStyle(font: title, fontSize: 15)),
            pw.Text(clean(phone), style: pw.TextStyle(font: bold, fontSize: 10)),
          ],
        ),
      ),
    ),
  );

  pw.Widget back(int size) {
    final side = size * _mm * codeOnTag;
    return disc(
      size,
      pw.CustomPaint(
        size: PdfPoint(side, side),
        painter: (canvas, area) {
          final square = area.x / code.side;
          canvas.setFillColor(PdfColors.black);
          for (final (:row, :column, :length) in code.runs) {
            // Counted from the bottom, on paper.
            canvas.drawRect(
              column * square,
              area.y - (row + 1) * square,
              length * square,
              square,
            );
          }
          canvas.fillPath();
        },
      ),
    );
  }

  final doc = pw.Document(title: 'Médaille de $petName', producer: 'Pawfolio');
  doc.addPage(
    pw.Page(
      pageTheme: style.page(PdfPageFormat.a4, margin: 40),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            clean('La médaille de $petName'),
            style: pw.TextStyle(font: title, fontSize: 24),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            "Imprime cette page à 100 %, sans l'ajuster au papier. Découpe les deux côtés d'une "
            'taille, colle-les dos à dos et plastifie-les, ou glisse-les dans un médaillon.',
          ),
          pw.SizedBox(height: 4),
          pw.Text("Avant de l'accrocher, scanne-la avec ton téléphone : il doit proposer "
              "d'appeler le ${clean(phone)}."),
          for (final size in tagSizes)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 22),
              child: pw.Row(
                children: [
                  pw.SizedBox(
                    width: 60,
                    child: pw.Text('$size mm', style: pw.TextStyle(font: bold)),
                  ),
                  // Two of each: the first one is often cut askew.
                  for (var copy = 0; copy < 2; copy++) ...[
                    front(size),
                    pw.SizedBox(width: 8),
                    back(size),
                    pw.SizedBox(width: 28),
                  ],
                ],
              ),
            ),
          pw.SizedBox(height: 26),
          pw.Container(
            width: 50 * _mm,
            height: 5,
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                left: pw.BorderSide(color: pdfMuted, width: 0.8),
                right: pw.BorderSide(color: pdfMuted, width: 0.8),
                bottom: pw.BorderSide(color: pdfMuted, width: 0.8),
              ),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            "Ce trait mesure 5 cm. S'il est plus court sur ta feuille, elle a été réduite.",
            style: PdfStyle.muted,
          ),
          pw.Spacer(),
          style.footer(context, 'Médaille préparée', now),
        ],
      ),
    ),
  );
  return doc.save();
}
