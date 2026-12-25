import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../care_sheet.dart';
import '../models/pet.dart';
import '../vets/vet_clinic.dart';
import 'pdf_style.dart';

/// Half a sheet of paper: read on a phone, where a full one would come out tiny.
Future<Uint8List> buildCareSheetPdf(CareSheet sheet, {required DateTime now}) async {
  final style = await PdfStyle.load();
  final PdfStyle(:bold, :title, :clean, :heading) = style;
  const muted = PdfStyle.muted;
  final pet = sheet.pet;

  // In one piece, a heading never ends a page alone.
  List<pw.Widget> section(String label, List<pw.Widget> children) => [
    pw.Inseparable(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [heading(label), children.first],
      ),
    ),
    ...children.skip(1),
  ];
  // Long enough to need several pages, maybe.
  List<pw.Widget> written(String label, String? text) => text == null
      ? const []
      : [heading(label), pw.Text(clean(text), overflow: pw.TextOverflow.span)];

  final doc = pw.Document(title: '${pet.name}, fiche de garde', producer: 'Pawfolio');
  doc.addPage(
    pw.MultiPage(
      pageTheme: style.page(PdfPageFormat.a5, margin: 28),
      footer: (context) => style.footer(context, 'Fiche préparée', now),
      build: (context) => [
        pw.Text(clean(pet.name), style: pw.TextStyle(font: title, fontSize: 28)),
        pw.Text(clean([petDescription(pet, now: now), ?sexLabel(pet)].join(' · ')), style: muted),
        // Asked for first when a pet has run away.
        if (pet.microchip case final microchip?)
          pw.Text('Puce ${microchipLabel(microchip)}', style: muted),
        if (stayLabel(sheet.from, sheet.until) case final stay?) ...[
          pw.SizedBox(height: 6),
          pw.Text(stay, style: pw.TextStyle(font: bold)),
        ],
        if (pet.allergies case final allergies?) style.allergies(allergies),
        ...written('Repas', pet.care.meals),
        if (sheet.tasks.isNotEmpty)
          ...section('À faire pendant la garde', [
            for (final task in sheet.tasks)
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 4, bottom: 4),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 11,
                      height: 11,
                      margin: const pw.EdgeInsets.only(top: 2, right: 10),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: pdfMuted),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(clean(task.label), style: pw.TextStyle(font: bold)),
                          pw.Text(clean(task.when)),
                          if (task.notes case final notes?) pw.Text(clean(notes), style: muted),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ]),
        ...written('Habitudes et consignes', pet.care.habits),
        ...written('À joindre en cas de besoin', pet.care.contact),
        if (sheet.vet case final vet?)
          ...section('Vétérinaire', [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(clean(vet.name), style: pw.TextStyle(font: bold)),
                if (vet.phone case final phone?)
                  pw.UrlLink(
                    destination: '${vet.callLink}',
                    child: pw.Text(phone, style: const pw.TextStyle(color: pdfBrand)),
                  ),
                if (vet.onCallPhone case final phone?)
                  pw.UrlLink(
                    destination: '${phoneLink(phone)}',
                    child: pw.Text(
                      "Quand c'est fermé : $phone",
                      style: const pw.TextStyle(color: pdfBrand),
                    ),
                  ),
                if (vet.address case final address?) pw.Text(clean(address)),
              ],
            ),
          ]),
      ],
    ),
  );
  return doc.save();
}
