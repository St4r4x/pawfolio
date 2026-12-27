import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/widgets/page_column.dart';

void main() {
  Future<void> show(WidgetTester tester, double width) async {
    tester.view
      ..physicalSize = Size(width, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: PageColumn(
          child: Scaffold(
            body: ListView(
              children: [
                for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('Ligne $i')),
              ],
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('a page takes the whole width of a phone', (tester) async {
    await show(tester, 390);
    expect(tester.getRect(find.byType(Scaffold)), const Rect.fromLTWH(0, 0, 390, 600));
  });

  testWidgets('a page stays in the middle of a wide window', (tester) async {
    await show(tester, 1200);
    expect(tester.getRect(find.byType(Scaffold)), const Rect.fromLTWH(280, 0, 640, 600));
  });

  testWidgets('the wheel scrolls it from either side too', (tester) async {
    await show(tester, 1200);
    double scrolled() =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;
    for (final (x, expected) in [(600.0, 100.0), (20.0, 200.0), (1190.0, 300.0)]) {
      final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(Offset(x, 300));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 100)));
      await tester.pump();
      expect(scrolled(), expected);
    }
  });
}
