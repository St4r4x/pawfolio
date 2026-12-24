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

  testWidgets('with a photoUrl, shows the photo instead of any icon', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: PetAvatar(species: 'dog', photoUrl: 'https://example.com/rex.jpg')),
    );

    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    final resized = avatar.backgroundImage as ResizeImage;
    expect(resized.imageProvider, isA<NetworkImage>().having((i) => i.url, 'url', 'https://example.com/rex.jpg'));
    expect(find.byType(SvgPicture), findsNothing);
    expect(find.byIcon(Icons.pets), findsNothing);
  });
}
