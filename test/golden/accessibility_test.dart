import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sample_app.dart';

// What Google Play's own checks look at, on every screen. They sit next to the
// reference pictures because they need the app's real fonts too.

void main() {
  setUpAll(prepareSampleApp);

  void check(String name, (String, List<Finder>) screen, [Gesture? gesture]) {
    // An overflow fails the test by itself.
    testWidgets('$name: nothing is cut when text is twice as large', (tester) async {
      await openSampleApp(tester, screen, textScale: 2, gesture: gesture);
      await openSampleApp(
        tester,
        screen,
        textScale: 2,
        size: const Size(320, 640),
        gesture: gesture,
      );
    });

    testWidgets('$name: nothing is cut on a phone held sideways', (tester) async {
      await openSampleApp(tester, screen, size: const Size(740, 360), gesture: gesture);
    });
  }

  void checkTaps(String name, (String, List<Finder>) screen, [Gesture? gesture]) =>
      testWidgets('$name: everything that can be tapped is large enough, and has a name', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await openSampleApp(tester, screen, gesture: gesture);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        semantics.dispose();
      });

  for (final MapEntry(key: name, value: screen) in {...sampleScreens, ...datedScreens}.entries) {
    checkTaps(name, screen);
    check(name, screen);
  }
  for (final MapEntry(key: name, value: (screen, gesture))
      in {...heldScreens, ...datedHeldScreens}.entries) {
    checkTaps(name, screen, gesture);
    check(name, screen, gesture);
  }
  // Under a finger, there is nothing else to tap.
  for (final MapEntry(key: name, value: (screen, gesture)) in slidScreens.entries) {
    check(name, screen, gesture);
  }
}
