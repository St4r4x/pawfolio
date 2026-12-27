import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sample_app.dart';

// Reference pictures of the key screens, in light and dark. After an intended
// change, redraw them with `flutter test --update-goldens test/golden` and
// look at the result.
//
// They only run on Linux, like CI: text is drawn slightly differently on macOS
// and Windows.

void main() {
  setUpAll(prepareSampleApp);

  void picture(
    String name,
    (String, List<Finder>) screen, {
    Gesture? gesture,
    Size size = const Size(390, 844),
  }) {
    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      final mode = themeMode == ThemeMode.light ? 'clair' : 'sombre';
      testWidgets('$name, $mode', skip: !Platform.isLinux, (tester) async {
        // Tests replace shadows with solid shapes unless told otherwise.
        debugDisableShadows = false;
        try {
          await openSampleApp(tester, screen, themeMode: themeMode, gesture: gesture, size: size);

          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/${name}_$mode.png'),
          );
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }

  for (final MapEntry(key: name, value: screen) in sampleScreens.entries) {
    picture(name, screen);
  }
  for (final MapEntry(key: name, value: (screen, gesture))
      in {...heldScreens, ...slidScreens}.entries) {
    picture(name, screen, gesture: gesture);
  }
  // In the browser of a computer.
  picture('ordinateur', ('/reminders', []), size: const Size(1280, 800));
}
