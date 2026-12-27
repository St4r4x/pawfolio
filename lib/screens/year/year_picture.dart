import 'package:flutter/material.dart';

import '../../formatting.dart';
import '../../pet_year.dart';
import '../../theme.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/pet_avatar.dart';

/// A photo of the picture, and the month it was taken, when that is known.
typedef PictureOfYear = ({ImageProvider photo, DateTime? takenOn});

/// A pet's year, to share as a picture. It looks the same whatever the phone's settings: it is
/// for others to look at.
class YearPicture extends StatelessWidget {
  const YearPicture(this.year, {required this.photos, super.key});

  /// What messages and social networks show without cutting it.
  static const size = Size(540, 675);

  /// How many photos there is room for.
  static const mostPhotos = 4;

  final PetYear year;

  /// In the order they were taken. A drawing takes their place when there are none.
  final List<PictureOfYear> photos;

  @override
  Widget build(BuildContext context) {
    final colors = pawfolioTheme.colorScheme;
    final base = pawfolioTheme.textTheme.bodyMedium!.copyWith(color: colors.onSurface, height: 1.2);
    TextStyle style(double size, [FontWeight weight = FontWeight.w600]) =>
        base.copyWith(fontSize: size, fontWeight: weight);
    Widget line(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style, maxLines: 1),
    );
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: size.width,
        height: size.height,
        color: colors.surface,
        padding: const EdgeInsets.fromLTRB(28, 22, 28, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            line(year.title, style(46, FontWeight.w800).copyWith(color: colors.primary)),
            line(year.description, style(20).copyWith(color: colors.onSurfaceVariant)),
            const SizedBox(height: 16),
            Expanded(child: _Photos(year, photos)),
            if (year.facts.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  for (final (value, label) in year.facts)
                    Expanded(
                      child: Column(
                        children: [
                          line(value, style(30, FontWeight.w800)),
                          line(label, style(16).copyWith(color: colors.onSurfaceVariant)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                const BrandLogo(size: 22),
                Text('Pawfolio', style: style(16).copyWith(color: colors.onSurfaceVariant)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One photo fills the room, two share it, a third one goes next to them, and four make two
/// rows. None is much wider than it is tall: its head and tail would be cut off.
class _Photos extends StatelessWidget {
  const _Photos(this.year, this.photos);

  final PetYear year;
  final List<PictureOfYear> photos;

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        // It would fly here from the pet's page.
        child: HeroMode(enabled: false, child: PetPortrait(pet: year.pet)),
      );
    }
    Widget side(Axis direction, List<Widget> children) => Flex(
      direction: direction,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [for (final child in children) Expanded(child: child)],
    );
    final pictures = [for (final photo in photos) _Photo(photo)];
    return side(Axis.horizontal, [
      if (pictures.length < 3)
        ...pictures
      else if (pictures.length == 3) ...[
        pictures.first,
        side(Axis.vertical, pictures.sublist(1)),
      ] else
        side(Axis.vertical, [
          side(Axis.horizontal, pictures.sublist(0, 2)),
          side(Axis.horizontal, pictures.sublist(2)),
        ]),
    ]);
  }
}

class _Photo extends StatelessWidget {
  const _Photo(this.picture);

  final PictureOfYear picture;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: pawfolioTheme.colorScheme.surfaceContainerHighest),
        Image(
          image: picture.photo,
          fit: BoxFit.cover,
          // Faces are rarely at the bottom.
          alignment: const Alignment(0, -0.4),
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
        if (picture.takenOn case final day?)
          Align(
            alignment: Alignment.bottomLeft,
            child: Container(
              margin: const EdgeInsets.all(10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                monthName(day),
                style: pawfolioTheme.textTheme.labelMedium!.copyWith(
                  color: Colors.white,
                  fontSize: 14,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
