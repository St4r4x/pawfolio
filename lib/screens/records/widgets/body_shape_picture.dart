import 'package:flutter/material.dart';

import '../../../body_shape.dart';

/// A pet seen from above, its head at the top: that is where its waist shows.
class BodyShapePicture extends StatelessWidget {
  const BodyShapePicture(this.shape, {required this.species, super.key});

  final BodyShape shape;
  final String species;

  static const _size = Size(60, 96);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CustomPaint(
        size: _size,
        painter: _FromAbove(
          shape,
          species: species,
          color: colors.onSurfaceVariant,
          lines: colors.surfaceContainerLow,
        ),
      ),
    );
  }
}

/// Drawn in a box of 100 by 160.
class _FromAbove extends CustomPainter {
  const _FromAbove(
    this.shape, {
    required this.species,
    required this.color,
    required this.lines,
  });

  final BodyShape shape;
  final String species;
  final Color color;

  /// Of the bones that show.
  final Color lines;

  /// How far each part of the body goes on either side of the spine.
  ({double chest, double ribs, double waist, double hips}) get _widths => switch (shape) {
    BodyShape.thin => (chest: 15, ribs: 17, waist: 8, hips: 14),
    BodyShape.ideal => (chest: 18, ribs: 22, waist: 15, hips: 20),
    BodyShape.round => (chest: 22, ribs: 32, waist: 36, hips: 30),
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 160);
    final fill = Paint()..color = color;
    final limb = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7;
    switch (species) {
      case 'rabbit':
        canvas.drawCircle(const Offset(50, 146), 8, fill);
      case 'cat':
        canvas.drawPath(
          Path()
            ..moveTo(50, 136)
            ..cubicTo(50, 150, 62, 158, 76, 146),
          limb..strokeWidth = 6,
        );
      default:
        canvas.drawPath(
          Path()
            ..moveTo(50, 136)
            ..quadraticBezierTo(50, 150, 58, 156),
          limb,
        );
    }
    canvas.drawPath(_body(), fill);
    // One by one: where two parts of a same path meet, there may be a hole.
    _head().forEach((part) => canvas.drawPath(part, fill));
    if (shape == BodyShape.thin) _drawBones(canvas);
  }

  /// One side down from the neck, and the other one back up.
  Path _body() {
    final (:chest, :ribs, :waist, :hips) = _widths;
    final path = Path()..moveTo(50, 34);
    for (final side in _sides) {
      double x(double width) => 50 + side * width;
      final down = [
        (x(9), 40.0, x(chest), 46.0, x(chest), 58.0),
        (x(chest), 66.0, x(ribs), 72.0, x(ribs), 82.0),
        (x(ribs), 94.0, x(waist), 96.0, x(waist), 106.0),
        (x(waist), 114.0, x(hips), 116.0, x(hips), 124.0),
        (x(hips), 136.0, x(12), 142.0, 50.0, 142.0),
      ];
      path.moveTo(50, 34);
      for (final (x1, y1, x2, y2, x3, y3) in down) {
        path.cubicTo(x1, y1, x2, y2, x3, y3);
      }
      path.close();
    }
    return path;
  }

  List<Path> _head() => switch (species) {
    'rabbit' => [
      _oval(const Offset(50, 26), 26, 32),
      // Its neck: light would show between it and the ears.
      _oval(const Offset(50, 42), 32, 20),
      // Laid back, along its neck.
      for (final side in _sides) _oval(Offset(50 + side * 15, 40), 9, 34, turned: -side * 0.35),
    ],
    'cat' => [
      _oval(const Offset(50, 26), 32, 28),
      for (final side in _sides)
        Path()
          ..moveTo(50 + side * 16, 26)
          ..lineTo(50 + side * 17, 6)
          ..lineTo(50 + side * 4, 15)
          ..close(),
    ],
    _ => [
      _oval(const Offset(50, 28), 28, 28),
      // Its nose.
      _oval(const Offset(50, 15), 15, 22),
      for (final side in _sides) _oval(Offset(50 + side * 15, 32), 10, 20, turned: -side * 0.4),
    ],
  };

  static const _sides = [-1.0, 1.0];

  Path _oval(Offset center, double width, double height, {double turned = 0}) => Path()
    ..addPath(
      Path()..addOval(Rect.fromCenter(center: Offset.zero, width: width, height: height)),
      Offset.zero,
      matrix4: (Matrix4.translationValues(center.dx, center.dy, 0)..rotateZ(turned)).storage,
    );

  void _drawBones(Canvas canvas) {
    final bone = Paint()
      ..color = lines
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.4;
    canvas.drawLine(const Offset(50, 56), const Offset(50, 128), bone);
    for (final y in [64.0, 72.0, 80.0, 88.0]) {
      for (final side in _sides) {
        canvas.drawPath(
          Path()
            ..moveTo(50 + side * 4, y)
            ..quadraticBezierTo(50 + side * 9, y + 1, 50 + side * 12, y + 5),
          bone,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FromAbove old) =>
      old.shape != shape || old.species != species || old.color != color || old.lines != lines;
}
