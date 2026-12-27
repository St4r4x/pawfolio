import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/widgets/quick_action.dart';
import 'package:pawfolio/widgets/record_tile.dart';
import 'package:pawfolio/widgets/swipe_actions.dart';

void main() {
  late List<String> done;
  late List<String> tiles;
  late Completer<bool>? answer;

  setUp(() {
    done = [];
    tiles = ['a', 'b', 'c'];
    answer = null;
  });

  Future<void> pump(WidgetTester tester, {bool reducesMotion = false}) => tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: const Size(800, 600), disableAnimations: reducesMotion),
        child: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ListView(
              children: [
                TileCard(
                  tiles: [
                    for (final tile in tiles)
                      SwipeActions(
                        key: ValueKey(tile),
                        toRight: QuickAction(Icons.check, 'Fait', () => done.add('fait $tile')),
                        toLeft: QuickAction.clearing(Icons.delete, 'Supprimer', () async {
                          done.add('supprimé $tile');
                          final isGone = await (answer?.future ?? Future.value(true));
                          if (isGone) setState(() => tiles.remove(tile));
                          return isGone;
                        }),
                        child: ListTile(title: Text(tile), onTap: () => done.add('ouvert $tile')),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  double left(WidgetTester tester, String tile) => tester.getTopLeft(find.text(tile)).dx;

  testWidgets('sliding a line far enough does what is behind it', (tester) async {
    await pump(tester);
    final before = left(tester, 'a');

    await tester.drag(find.text('a'), const Offset(400, 0));
    await tester.pumpAndSettle();

    expect(done, ['fait a']);
    expect(left(tester, 'a'), before);
  });

  testWidgets('letting go too early changes nothing', (tester) async {
    await pump(tester);
    final before = left(tester, 'a');

    final finger = await tester.startGesture(tester.getCenter(find.text('a')));
    await finger.moveBy(const Offset(30, 0));
    await finger.moveBy(const Offset(120, 0));
    await tester.pump();
    expect(find.text('Fait'), findsOneWidget);
    expect(left(tester, 'a'), greaterThan(before));
    await finger.up();
    await tester.pumpAndSettle();

    expect(done, isEmpty);
    expect(left(tester, 'a'), before);
    expect(find.text('Fait'), findsNothing);
  });

  testWidgets('the phone vibrates when letting go is enough, and when it no longer is', (
    tester,
  ) async {
    final vibrations = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
      call,
    ) async {
      if (call.method == 'HapticFeedback.vibrate') vibrations.add(call.arguments);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pump(tester);

    final finger = await tester.startGesture(tester.getCenter(find.text('a')));
    await finger.moveBy(const Offset(30, 0));
    await finger.moveBy(const Offset(200, 0));
    expect(vibrations, isEmpty);
    await finger.moveBy(const Offset(200, 0));
    expect(vibrations, hasLength(1));
    await finger.moveBy(const Offset(-300, 0));
    expect(vibrations, hasLength(2));
    await finger.up();
    await tester.pumpAndSettle();

    expect(done, isEmpty);
  });

  testWidgets('a flick is enough, but not the other way', (tester) async {
    await pump(tester);

    await tester.fling(find.text('a'), const Offset(150, 0), 1500);
    await tester.pumpAndSettle();
    expect(done, ['fait a']);

    final finger = await tester.startGesture(tester.getCenter(find.text('b')));
    await finger.moveBy(const Offset(30, 0));
    await finger.moveBy(const Offset(400, 0), timeStamp: const Duration(milliseconds: 100));
    // Thrown back to its place.
    for (var i = 1; i <= 5; i++) {
      await finger.moveBy(const Offset(-20, 0), timeStamp: Duration(milliseconds: 100 + 8 * i));
    }
    await finger.up(timeStamp: const Duration(milliseconds: 142));
    await tester.pumpAndSettle();
    expect(done, ['fait a']);
  });

  testWidgets('a deleted line leaves, and the others close up', (tester) async {
    await pump(tester);
    final height = tester.getSize(find.byType(TileCard)).height;
    final second = tester.getTopLeft(find.text('b')).dy;

    await tester.drag(find.text('a'), const Offset(-400, 0));
    await tester.pump();
    expect(done, ['supprimé a']);
    await tester.pump(const Duration(milliseconds: 200));
    // On its way, not gone at once.
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getTopLeft(find.text('b')).dy, lessThan(second));
    expect(tester.getSize(find.byType(TileCard)).height, lessThan(height));
    await tester.pumpAndSettle();

    expect(find.text('a'), findsNothing);
    expect(tester.getSize(find.byType(TileCard)).height, lessThan(height * 0.7));
  });

  testWidgets('a line that could not be deleted comes back', (tester) async {
    answer = Completer();
    await pump(tester);
    final before = left(tester, 'a');

    await tester.drag(find.text('a'), const Offset(-400, 0));
    await tester.pumpAndSettle();
    // Out of the way until the server answers, and nothing more to do with it.
    expect(left(tester, 'a'), lessThan(-700));
    await tester.drag(find.text('Supprimer'), const Offset(400, 0), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(done, ['supprimé a']);

    answer!.complete(false);
    await tester.pumpAndSettle();

    expect(left(tester, 'a'), before);
    answer = null;
    await tester.drag(find.text('a'), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text('a'), findsNothing);
  });

  testWidgets('a line that is still in its list is not lost', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SwipeActions(
            toRight: QuickAction.clearing(Icons.check, 'Donné', () async => true),
            child: const ListTile(title: Text('a')),
          ),
        ),
      ),
    );
    final before = left(tester, 'a');

    await tester.drag(find.text('a'), const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(left(tester, 'a'), greaterThan(700));
    // The list could not be loaded again.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(left(tester, 'a'), before);
  });

  testWidgets('a line without an action on one side stays put that way', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SwipeActions(
            toRight: QuickAction(Icons.check, 'Fait', () => done.add('fait')),
            child: const ListTile(title: Text('a')),
          ),
        ),
      ),
    );
    final before = left(tester, 'a');

    final finger = await tester.startGesture(tester.getCenter(find.text('a')));
    await finger.moveBy(const Offset(-30, 0));
    await finger.moveBy(const Offset(-400, 0));
    await tester.pump();
    expect(left(tester, 'a'), before);
    await finger.up();
    await tester.pumpAndSettle();
    expect(done, isEmpty);
  });

  testWidgets('a screen reader offers the same actions', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);

    final line = tester.getSemantics(find.text('a'));
    final actions = {
      for (final id in line.getSemanticsData().customSemanticsActionIds!)
        CustomSemanticsAction.getAction(id)!.label: id,
    };
    expect(actions.keys, ['Fait', 'Supprimer']);
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.customAction,
        nodeId: line.id,
        viewId: tester.view.viewId,
        arguments: actions['Fait'],
      ),
    );
    expect(done, ['fait a']);
    semantics.dispose();
  });

  testWidgets('without animations, a line is gone at once', (tester) async {
    await pump(tester, reducesMotion: true);

    await tester.drag(find.text('a'), const Offset(-400, 0));
    await tester.pump();
    await tester.pump();

    expect(find.text('a'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a line that comes back opens where it was', (tester) async {
    late StateSetter change;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return ListView(
                children: [
                  TileCard(
                    tiles: [
                      for (final tile in tiles) ListTile(key: ValueKey(tile), title: Text(tile)),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    final height = tester.getSize(find.byType(TileCard)).height;

    change(() => tiles = ['a', 'c']);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('b'), findsOneWidget);
    // Undone before it was gone.
    change(() => tiles = ['a', 'b', 'c']);
    await tester.pumpAndSettle();
    expect(find.text('b'), findsOneWidget);
    expect(tester.getSize(find.byType(TileCard)).height, height);

    change(() => tiles = ['a', 'c']);
    await tester.pumpAndSettle();
    expect(find.text('b'), findsNothing);
    change(() => tiles = ['a', 'b', 'c']);
    await tester.pump();
    expect(tester.getSize(find.byType(TileCard)).height, lessThan(height));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(TileCard)).height, height);
    expect(
      tester.getTopLeft(find.text('b')).dy,
      inExclusiveRange(
        tester.getTopLeft(find.text('a')).dy,
        tester.getTopLeft(find.text('c')).dy,
      ),
    );
  });

  testWidgets('another list altogether replaces the first one at once', (tester) async {
    late StateSetter change;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return ListView(
                children: [
                  TileCard(
                    tiles: [
                      for (final tile in tiles) ListTile(key: ValueKey(tile), title: Text(tile)),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    change(() => tiles = ['d', 'e', 'f']);
    await tester.pump();

    expect(find.text('a'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
