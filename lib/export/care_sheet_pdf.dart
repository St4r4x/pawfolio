import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../care_sheet.dart';
import '../formatting.dart';
import '../models/pet.dart';

// The light theme's colors: a sheet of paper is white.
const _brand = PdfColor.fromInt(0xFFA13D26);
const _brandSoft = PdfColor.fromInt(0xFFF7E9E4);
const _ink = PdfColor.fromInt(0xFF1A1412);
const _muted = PdfColor.fromInt(0xFF665B56);

/// Half a sheet of paper: read on a phone, where a full one would come out tiny.
Future<Uint8List> buildCareSheetPdf(CareSheet sheet, {required DateTime now}) async {
  final [text, bold, title] = [
    for (final weight in ['Medium', 'Bold', 'ExtraBold'])
      pw.TtfFont(await rootBundle.load('assets/fonts/Manrope-$weight.ttf')),
  ];
  // What the font can't draw, such as emojis, would come out as crossed boxes.
  final known = TtfParser(text.data).charToGlyphIndexMap;
  String clean(String text) => String.fromCharCodes(
    text.runes.where((rune) => rune == 0x0A || known.containsKey(rune)),
  ).replaceAll(RegExp(' +(?=[.,])'), '').trim();

  final pet = sheet.pet;
  final muted = const pw.TextStyle(color: _muted, fontSize: 10);

  pw.Widget heading(String label) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 12, bottom: 2),
    child: pw.Text(label, style: pw.TextStyle(font: bold, fontSize: 13, color: _brand)),
  );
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
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(28),
        theme: pw.ThemeData(
          defaultTextStyle: pw.TextStyle(font: text, fontSize: 10.5, color: _ink, lineSpacing: 1.5),
        ),
      ),
      footer: (context) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12),
        child: pw.Text(
          'Fiche préparée avec Pawfolio le ${fullDate(now)}'
          '${context.pagesCount > 1 ? ' · ${context.pageNumber}/${context.pagesCount}' : ''}',
          style: muted.copyWith(fontSize: 8),
        ),
      ),
      build: (context) => [
        pw.Text(clean(pet.name), style: pw.TextStyle(font: title, fontSize: 28)),
        pw.Text(clean([petDescription(pet), ?sexLabel(pet)].join(' · ')), style: muted),
        // Asked for first when a pet has run away.
        if (pet.microchip case final microchip?)
          pw.Text('Puce ${microchipLabel(microchip)}', style: muted),
        if (stayLabel(sheet.from, sheet.until) case final stay?) ...[
          pw.SizedBox(height: 6),
          pw.Text(stay, style: pw.TextStyle(font: bold)),
        ],
        if (pet.allergies case final allergies?) ...[
          pw.SizedBox(height: 10),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const pw.BoxDecoration(
              color: _brandSoft,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(10)),
            ),
            child: pw.Text(
              'Allergies : ${clean(allergies)}',
              style: pw.TextStyle(font: bold, color: _brand),
            ),
          ),
        ],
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
                        border: pw.Border.all(color: _muted),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(clean(task.label), style: pw.TextStyle(font: bold)),
                          pw.Text(capitalized(withTime(weekdayDate(task.date), task.time))),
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
                    child: pw.Text(phone, style: const pw.TextStyle(color: _brand)),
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
