import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/widgets/pet_avatar.dart';

void main() {
  for (final species in ['dog', 'cat']) {
    testWidgets('a $species with no photo is drawn', (tester) async {
      await tester.pumpWidget(MaterialApp(home: PetAvatar(species: species)));

      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.backgroundImage, isNull);
      final drawing = tester.widget<SvgPicture>(find.byType(SvgPicture));
      expect((drawing.bytesLoader as SvgAssetLoader).assetName, 'assets/illustrations/pet_$species.svg');
      expect(find.byIcon(Icons.pets), findsNothing);
    });
  }

  testWidgets('other species with no photoUrl falls back to the paw icon', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PetAvatar(species: 'other')));

    expect(find.byType(SvgPicture), findsNothing);
    expect(find.byIcon(Icons.pets), findsOneWidget);
  });

  testWidgets('a photo that cannot be read leaves the drawing', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: PetAvatar(species: 'dog', photoUrl: 'https://example.com/rex.jpg')),
    );
    final resized = tester.widget<Image>(find.byType(Image)).image as ResizeImage;
    expect(resized.imageProvider, isA<NetworkImage>().having((i) => i.url, 'url', 'https://example.com/rex.jpg'));
    // Not while it is on its way.
    expect(find.byType(SvgPicture), findsNothing);

    // Every download fails in tests.
    await tester.pumpAndSettle();
    expect(find.byType(SvgPicture), findsOneWidget);
  });
}
