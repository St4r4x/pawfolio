import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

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
    // The backdrop is part of the drawing, so it stays the same in dark mode.
    final (backdrop, drawing) = switch (species) {
      'dog' => (const Color(0xFFE3B893), 'pet_dog'),
      'cat' => (const Color(0xFFAFC4B9), 'pet_cat'),
      _ => (const Color(0xFFDACDA8), null),
    };
    final photoUrl = this.photoUrl;
    return CircleAvatar(
      radius: radius,
      backgroundColor: backdrop,
      backgroundImage: photoUrl == null
          ? null
          : ResizeImage(NetworkImage(photoUrl), width: (radius * 2).round()),
      onBackgroundImageError: photoUrl == null ? null : (_, _) {},
      child: photoUrl != null
          ? null
          : drawing != null
          ? ClipOval(child: SvgPicture.asset('assets/illustrations/$drawing.svg'))
          : Icon(Icons.pets, color: const Color(0xFF5B4738), size: radius),
    );
  }
}
