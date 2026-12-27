import 'package:qr/qr.dart';

import 'models/pet.dart';

/// Whether it wears a collar, and something on it.
bool canWearTag(Pet pet) => !pet.isInMemory && (pet.species == 'dog' || pet.species == 'cat');

/// The numbers that start with 0 like the others in France, but have another country's code
/// from everywhere else.
const _overseas = {
  '590': ['590', '690', '691'], // Guadeloupe
  '594': ['594', '694'], // Guyane
  '596': ['596', '696', '697'], // Martinique
  '262': ['262', '263', '269', '639', '692', '693'], // La Réunion, Mayotte
};

/// [typed] as any phone in the world can call it, such as "+33612345678". A number that starts
/// with a single 0 is taken for a French one. Null when it isn't a whole number.
String? dialable(String typed) {
  // "+33 (0)6 12…", as some write it.
  final number = typed.replaceAll('(0)', '').replaceAll(RegExp(r'[\s.\-/()\u00a0\u202f]'), '');
  final abroad = RegExp(r'^(?:\+|00)([1-9]\d{7,14})$').firstMatch(number)?[1];
  if (abroad != null) return '+$abroad';
  final french = RegExp(r'^0([1-9]\d{8})$').firstMatch(number)?[1];
  if (french == null) return null;
  final code = _overseas.entries
      .where((entry) => entry.value.any(french.startsWith))
      .firstOrNull
      ?.key;
  return '+${code ?? 33}$french';
}

/// [typed] as it is read on a tag: two digits at a time for a French number.
String spelled(String typed) {
  final digits = typed.replaceAll(RegExp(r'\D'), '');
  if (!RegExp(r'^\s*0[1-9]').hasMatch(typed) || digits.length != 10) return typed.trim();
  return [for (var i = 0; i < 10; i += 2) digits.substring(i, i + 2)].join(' ');
}

/// What a phone reads on the tag: a number to call, and nothing else. It works without a
/// connection, without the app, and for as long as the number does.
String tagLink(String dialable) => 'tel:$dialable';

/// The dark squares of a QR code, on [side] rows of as many.
class TagCode {
  TagCode(String content)
    : _image = QrImage(
        // A tag gets scratched: a quarter of it may be missing.
        QrCode.fromData(data: content, errorCorrectLevel: QrErrorCorrectLevel.Q),
      );

  final QrImage _image;

  int get side => _image.moduleCount;

  /// Side by side, dark squares are a single one: nothing shows between them once printed.
  Iterable<({int row, int column, int length})> get runs sync* {
    for (var row = 0; row < side; row++) {
      var column = 0;
      while (column < side) {
        final start = column;
        while (column < side && _image.isDark(row, column)) {
          column++;
        }
        if (column > start) yield (row: row, column: start, length: column - start);
        column++;
      }
    }
  }
}

/// How much white a QR code needs around it, in squares.
const quietSquares = 4;

/// The tags there are in shops, from a small cat's to a big dog's, in millimetres across.
const tagSizes = [20, 25, 30, 35];

/// How much of the tag the QR code takes: its corners stay [quietSquares] away from the edge.
const codeOnTag = 0.58;
