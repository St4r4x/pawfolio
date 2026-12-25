import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/pet.dart';

const _pawColor = Color(0xFF5B4738);

/// The backdrop is part of the drawing, so it stays the same in dark mode.
Color speciesBackdrop(String species) => switch (species) {
  'dog' => const Color(0xFFE3B893),
  'cat' => const Color(0xFFAFC4B9),
  'rabbit' => const Color(0xFFD8BFC0),
  'rodent' => const Color(0xFFD9CBB0),
  'bird' => const Color(0xFFB9CBD8),
  _ => const Color(0xFFDACDA8),
};

String? _drawingOf(String species) => switch (species) {
  'dog' || 'cat' || 'rabbit' || 'rodent' || 'bird' => 'assets/illustrations/pet_$species.svg',
  _ => null,
};

/// A pet's photo or, without one, a drawing of its species.
class PetAvatar extends StatelessWidget {
  const PetAvatar({
    required this.species,
    this.radius = 20,
    this.photoUrl,
    super.key,
  });

  final String species;
  final double radius;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final photoUrl = this.photoUrl;
    final size = radius * 2;
    final drawing = _drawingOf(species);
    final drawn = drawing != null
        ? SvgPicture.asset(drawing)
        : Icon(Icons.pets, color: _pawColor, size: radius);
    return CircleAvatar(
      radius: radius,
      backgroundColor: speciesBackdrop(species),
      child: ClipOval(
        child: photoUrl == null
            ? drawn
            : Image.network(
                photoUrl,
                width: size,
                height: size,
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                // Without a connection, say.
                errorBuilder: (_, _, _) => drawn,
              ),
      ),
    );
  }
}

/// The same picture, filling its box edge to edge. It flies from the home
/// screen's card to the top of the pet's page.
class PetPortrait extends StatelessWidget {
  const PetPortrait({required this.pet, super.key});

  final Pet pet;

  @override
  Widget build(BuildContext context) {
    final drawing = _drawingOf(pet.species);
    // Drawn from the bottom edge up, with some air above the ears.
    final drawn = FractionallySizedBox(
      heightFactor: 0.93,
      alignment: Alignment.bottomCenter,
      child: drawing != null
          ? SvgPicture.asset(drawing, alignment: Alignment.bottomCenter)
          : const FittedBox(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Icon(Icons.pets, color: _pawColor),
              ),
            ),
    );
    return Hero(
      tag: 'portrait-${pet.id}',
      child: Container(
        width: double.infinity,
        height: double.infinity,
        color: speciesBackdrop(pet.species),
        child: pet.photoUrl == null
            ? drawn
            : Image.network(
                pet.photoUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => drawn,
              ),
      ),
    );
  }
}
