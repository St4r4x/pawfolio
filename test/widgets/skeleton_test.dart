import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/widgets/skeleton.dart';

void main() {
  Future<double Function()> pump(WidgetTester tester, {required bool disableAnimations}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
            child: const Skeleton(child: SkeletonBox()),
          ),
        ),
      ),
    );
    final fade = find.ancestor(
      of: find.byType(SkeletonBox),
      matching: find.byType(FadeTransition),
    );
    return () => tester.widget<FadeTransition>(fade.first).opacity.value;
  }

  testWidgets('breathes while something loads', (tester) async {
    final opacity = await pump(tester, disableAnimations: false);
    final before = opacity();
    await tester.pump(const Duration(milliseconds: 400));
    expect(opacity(), isNot(before));
  });

  testWidgets('stays still when animations are turned off', (tester) async {
    final opacity = await pump(tester, disableAnimations: true);
    expect(opacity(), 1);
    // Nothing left running, or this would never settle.
    await tester.pumpAndSettle();
    expect(opacity(), 1);
  });

  testWidgets('is announced as loading', (tester) async {
    await pump(tester, disableAnimations: true);
    expect(find.bySemanticsLabel('Chargement'), findsOneWidget);
  });
}
