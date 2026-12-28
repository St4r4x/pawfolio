import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pawfolio/photo_crop.dart';
import 'package:pawfolio/screens/photo_crop_screen.dart';
import 'package:pawfolio/theme.dart';

const _red = (220, 30, 30);
const _green = (30, 180, 60);
const _blue = (40, 60, 210);

/// Three squares side by side: red, green, blue.
Uint8List _flag({int side = 400}) {
  final flag = img.Image(width: side * 3, height: side);
  for (final (index, (r, g, b)) in const [_red, _green, _blue].indexed) {
    img.fillRect(
      flag,
      x1: side * index,
      y1: 0,
      x2: side * (index + 1) - 1,
      y2: side - 1,
      color: img.ColorRgb8(r, g, b),
    );
  }
  return img.encodePng(flag);
}

Matcher _isAbout((int, int, int) color) => predicate<img.Pixel>(
  (pixel) =>
      (pixel.r - color.$1).abs() < 12 &&
      (pixel.g - color.$2).abs() < 12 &&
      (pixel.b - color.$3).abs() < 12,
  'about $color',
);

void main() {
  group('the part that is kept', () {
    Future<img.Image> crop(WidgetTester tester, Uint8List photo, ui.Rect part) async =>
        (await tester.runAsync(() async {
          final decoded = await decodeImageFromList(photo);
          final kept = await croppedPhoto(decoded, part);
          decoded.dispose();
          return img.decodeJpg(kept)!;
        }))!;

    testWidgets('is what was asked for, at its own size', (tester) async {
      final kept = await crop(tester, _flag(), const Rect.fromLTWH(400, 0, 400, 400));
      expect((kept.width, kept.height), (400, 400));
      for (final (x, y) in [(5, 5), (200, 200), (395, 395)]) {
        expect(kept.getPixel(x, y), _isAbout(_green));
      }
    });

    testWidgets('is never larger than a screen', (tester) async {
      final kept = await crop(
        tester,
        img.encodePng(img.Image(width: 1600, height: 1500)),
        const Rect.fromLTWH(50, 0, 1500, 1500),
      );
      expect((kept.width, kept.height), (1280, 1280));
    });

    testWidgets('is white where the photo is transparent', (tester) async {
      final kept = await crop(
        tester,
        img.encodePng(img.Image(width: 40, height: 40, numChannels: 4)),
        const Rect.fromLTWH(0, 0, 40, 40),
      );
      expect(kept.getPixel(20, 20), _isAbout((255, 255, 255)));
    });
  });

  group('a photo made smaller', () {
    Future<Uint8List> shrink(WidgetTester tester, Uint8List photo, int longest) async =>
        (await tester.runAsync(() => shrunkPhoto(photo, longest)))!;

    testWidgets('keeps its shape', (tester) async {
      final small = img.decodeJpg(await shrink(tester, _flag(), 300))!;
      expect((small.width, small.height), (300, 100));
      for (final (x, color) in [(50, _red), (150, _green), (250, _blue)]) {
        expect(small.getPixel(x, 50), _isAbout(color));
      }
    });

    testWidgets('comes out the right way up', (tester) async {
      // 40 by 24, to be turned upright.
      final photo = File('test/fixtures/photo_with_location.jpg').readAsBytesSync();
      final small = img.decodeJpg(await shrink(tester, photo, 20))!;
      expect((small.width, small.height), (12, 20));
    });

    testWidgets('is left alone when it is small enough, or when nothing can read it', (
      tester,
    ) async {
      final photo = _flag(side: 100);
      expect(await shrink(tester, photo, 300), same(photo));
      final unknown = Uint8List.fromList([1, 2, 3]);
      expect(await shrink(tester, unknown, 300), same(unknown));
    });
  });

  group('the page', () {
    late Uint8List? kept;
    late bool closed;

    Future<void> open(WidgetTester tester, Uint8List photo) async {
      kept = null;
      closed = false;
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: pawfolioTheme,
            home: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async {
                  kept = await ref.read(photoCropperProvider)(context, photo);
                  closed = true;
                },
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('Ouvrir'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
    }

    /// The JPEG is made for real, on another thread.
    Future<img.Image> keep(WidgetTester tester) async {
      await tester.runAsync(() async {
        await tester.tap(find.text('Garder cette photo'));
        for (var tries = 0; tries < 100 && !closed; tries++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      return img.decodeJpg(kept!)!;
    }

    testWidgets('keeps the middle, unless told otherwise', (tester) async {
      await open(tester, _flag());
      expect(find.text('Recadrer la photo'), findsOneWidget);
      final photo = await keep(tester);
      expect((photo.width, photo.height), (400, 400));
      expect(photo.getPixel(5, 200), _isAbout(_green));
      expect(photo.getPixel(395, 200), _isAbout(_green));
    });

    testWidgets('keeps what was moved into the square, and no further than its edge', (
      tester,
    ) async {
      await open(tester, _flag());
      await tester.drag(find.byType(InteractiveViewer), const Offset(1000, 0));
      await tester.pumpAndSettle();
      expect((await keep(tester)).getPixel(200, 200), _isAbout(_red));

      await open(tester, _flag());
      await tester.drag(find.byType(InteractiveViewer), const Offset(-1000, 40));
      await tester.pumpAndSettle();
      final last = await keep(tester);
      for (final (x, y) in [(5, 5), (394, 394)]) {
        expect(last.getPixel(x, y), _isAbout(_blue));
      }
    });

    testWidgets('zooms around the middle with the slider', (tester) async {
      await open(tester, _flag());
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect((slider.min, slider.max, slider.value), (1, 2.5, 1));
      slider.onChanged!(2);
      await tester.pump();
      expect(tester.widget<Slider>(find.byType(Slider)).value, 2);
      final photo = await keep(tester);
      expect((photo.width, photo.height), (200, 200));
      expect(photo.getPixel(5, 5), _isAbout(_green));
    });

    testWidgets('zooms with two fingers', (tester) async {
      await open(tester, _flag());
      final middle = tester.getCenter(find.byType(InteractiveViewer));
      final one = await tester.startGesture(middle - const Offset(40, 0));
      final other = await tester.startGesture(middle + const Offset(40, 0));
      await one.moveBy(const Offset(-40, 0));
      await other.moveBy(const Offset(40, 0));
      await tester.pump();
      await one.up();
      await other.up();
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(find.byType(Slider)).value, greaterThan(1.3));
    });

    testWidgets('has nothing to zoom into in a tiny photo', (tester) async {
      await open(tester, _flag(side: 100));
      expect(find.byType(Slider), findsNothing);
      expect((await keep(tester)).width, 100);
    });

    testWidgets('keeps nothing when it is left', (tester) async {
      await open(tester, _flag());
      await tester.runAsync(() async {
        await tester.tap(find.byType(CloseButton));
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(kept, isNull);
    });

    testWidgets('is not shown for a photo that nothing here can draw', (tester) async {
      final unknown = Uint8List.fromList('not a photo'.codeUnits);
      await open(tester, unknown);
      expect(find.text('Recadrer la photo'), findsNothing);
      expect(kept, unknown);
    });

    testWidgets('fits a phone on its side', (tester) async {
      await open(tester, _flag());
      tester.view.physicalSize = const Size(800, 400);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Garder cette photo'), findsOneWidget);
      expect((await keep(tester)).getPixel(200, 200), _isAbout(_green));
    });
  });
}
