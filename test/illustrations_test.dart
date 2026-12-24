import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // On a phone, drawing a gradient that has no colors kills the app. The SVG
  // library ends up with one when a gradient borrows its colors from another
  // through href. Tests run on a different renderer, which draws it fine: only
  // the file itself can be checked here.
  test('every gradient in the drawings has its own colors', () {
    final gradient = RegExp(
      r'<(linear|radial)Gradient\b[^>]*?(/>|>(.*?)</\1Gradient>)',
      dotAll: true,
    );
    final drawings = Directory('assets')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.svg'));
    expect(drawings, isNotEmpty);

    for (final drawing in drawings) {
      for (final match in gradient.allMatches(drawing.readAsStringSync())) {
        expect(match[3] ?? '', contains('<stop'), reason: '${drawing.path}: ${match[0]}');
      }
    }
  });
}
