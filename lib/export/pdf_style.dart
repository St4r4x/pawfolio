import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../formatting.dart';
import '../models/pet.dart';

// The light theme's colors: a sheet of paper is white.
const pdfBrand = PdfColor.fromInt(0xFFA13D26);
const pdfBrandSoft = PdfColor.fromInt(0xFFF7E9E4);
const pdfInk = PdfColor.fromInt(0xFF1A1412);
const pdfMuted = PdfColor.fromInt(0xFF665B56);

/// What the documents made by the app look like, in its own font: those every PDF
/// reader has know neither "œ" nor "’".
class PdfStyle {
  PdfStyle._(this.text, this.bold, this.title)
    : _known = TtfParser(text.data).charToGlyphIndexMap;

  static Future<PdfStyle> load() async {
    final [text, bold, title] = [
      for (final weight in ['Medium', 'Bold', 'ExtraBold'])
        pw.TtfFont(await rootBundle.load('assets/fonts/Manrope-$weight.ttf')),
    ];
    return PdfStyle._(text, bold, title);
  }

  final pw.TtfFont text;
  final pw.TtfFont bold;
  final pw.TtfFont title;
  final Map<int, int> _known;

  static const muted = pw.TextStyle(color: pdfMuted, fontSize: 10);

  pw.PageTheme page(PdfPageFormat format, {required double margin}) => pw.PageTheme(
    pageFormat: format,
    margin: pw.EdgeInsets.all(margin),
    theme: pw.ThemeData(
      defaultTextStyle: pw.TextStyle(font: text, fontSize: 10.5, color: pdfInk, lineSpacing: 1.5),
    ),
  );

  /// Says where [what] comes from, and which page this is when there are several.
  pw.Widget footer(pw.Context context, String what, DateTime now) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 12),
    child: pw.Text(
      '$what avec Pawfolio le ${fullDate(now)}'
      '${context.pagesCount > 1 ? ' · ${context.pageNumber}/${context.pagesCount}' : ''}',
      style: muted.copyWith(fontSize: 8),
    ),
  );

  pw.Widget heading(String label) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 12, bottom: 2),
    child: pw.Text(label, style: pw.TextStyle(font: bold, fontSize: 13, color: pdfBrand)),
  );

  /// The allergies and conditions of [pet], hard to miss. Null without any.
  pw.Widget? warnings(Pet pet) {
    final lines = [
      if (pet.allergies case final allergies?) 'Allergies : ${clean(allergies)}',
      if (pet.conditions case final conditions?) 'Maladies chroniques : ${clean(conditions)}',
    ];
    if (lines.isEmpty) return null;
    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const pw.BoxDecoration(
        color: pdfBrandSoft,
        borderRadius: pw.BorderRadius.all(pw.Radius.circular(10)),
      ),
      child: pw.Text(
        lines.join('\n'),
        style: pw.TextStyle(font: bold, color: pdfBrand, lineSpacing: 3),
      ),
    );
  }

  /// [text] without what the font can't draw, such as emojis: it would come out as
  /// crossed boxes.
  ///
  /// Fractions are spelled out instead. Without its "⅓", a third of a tablet would
  /// be a whole one.
  String clean(String text) {
    final spelledOut = text.replaceAllMapped(RegExp(r'(\d?)([⅐-⅞])'), (match) {
      final [_, digit!, fraction!] = match.groups([0, 1, 2]);
      return '$digit${digit.isEmpty ? '' : ' '}${_fractions[fraction]!}';
    });
    return String.fromCharCodes(
      spelledOut.runes.where((rune) => rune == 0x0A || _known.containsKey(rune)),
    ).replaceAll(RegExp(' +(?=[.,])'), '').trim();
  }
}

/// Those a keyboard offers and the font lacks. It has ½, ¼ and ¾.
const _fractions = {
  '⅐': '1/7', '⅑': '1/9', '⅒': '1/10', '⅓': '1/3', '⅔': '2/3', //
  '⅕': '1/5', '⅖': '2/5', '⅗': '3/5', '⅘': '4/5', '⅙': '1/6', '⅚': '5/6',
  '⅛': '1/8', '⅜': '3/8', '⅝': '5/8', '⅞': '7/8',
};
