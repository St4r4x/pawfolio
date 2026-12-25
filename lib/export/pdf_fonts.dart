import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// The app's own font: those every PDF reader has know neither "œ" nor "’".
class PdfFonts {
  PdfFonts._(this.text, this.bold, this.title)
    : _known = TtfParser(text.data).charToGlyphIndexMap;

  static Future<PdfFonts> load() async {
    final [text, bold, title] = [
      for (final weight in ['Medium', 'Bold', 'ExtraBold'])
        pw.TtfFont(await rootBundle.load('assets/fonts/Manrope-$weight.ttf')),
    ];
    return PdfFonts._(text, bold, title);
  }

  final pw.TtfFont text;
  final pw.TtfFont bold;
  final pw.TtfFont title;
  final Map<int, int> _known;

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
