import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The app's icon, half dog, half cat.
class BrandLogo extends StatelessWidget {
  const BrandLogo({this.size = 72, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * 0.24),
    child: SvgPicture.asset(
      'assets/illustrations/app_icon.svg',
      width: size,
      height: size,
      // The name is always written next to it.
      excludeFromSemantics: true,
    ),
  );
}
