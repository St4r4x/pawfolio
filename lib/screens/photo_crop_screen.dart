import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../photo_crop.dart';
import '../theme.dart';
import '../widgets/submit_button.dart';

/// Lets the user choose what to keep of a photo. Null if they gave up.
typedef PhotoCropper = Future<Uint8List?> Function(BuildContext context, Uint8List photo);

final photoCropperProvider = Provider<PhotoCropper>((ref) => _crop);

Future<Uint8List?> _crop(BuildContext context, Uint8List photo) async {
  final ui.Image decoded;
  try {
    decoded = await decodeImageFromList(photo);
  } catch (error) {
    // A format this phone can't draw: it may still be one that others can.
    debugPrint('Could not open the photo to crop it: $error');
    return photo;
  }
  try {
    if (!context.mounted) return null;
    return await Navigator.of(context, rootNavigator: true).push<Uint8List>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PhotoCropScreen(decoded),
      ),
    );
  } finally {
    // Once the page is gone for good: it is still drawn while it leaves.
    Future.delayed(const Duration(seconds: 1), decoded.dispose);
  }
}

/// A photo to move and to zoom into, behind the square that will be kept. The circle in it is
/// what most pages show.
class PhotoCropScreen extends StatefulWidget {
  const PhotoCropScreen(this.photo, {super.key});

  final ui.Image photo;

  @override
  State<PhotoCropScreen> createState() => _PhotoCropScreenState();
}

class _PhotoCropScreenState extends State<PhotoCropScreen> {
  /// The square is always worked with at this size, whatever the screen makes of it: turning
  /// the phone changes nothing to what is in it.
  static const _side = 320.0;

  /// Fewer pixels than that would only be a blur.
  static const _fewestPixels = 160;

  late final double _shortest = min(widget.photo.width, widget.photo.height).toDouble();

  /// The photo, at the smallest that fills the square.
  late final Size _shown =
      Size(widget.photo.width.toDouble(), widget.photo.height.toDouble()) * (_side / _shortest);
  late final double _mostZoom = (_shortest / _fewestPixels).clamp(1, 6);

  late final _view = TransformationController(
    Matrix4.translationValues((_side - _shown.width) / 2, (_side - _shown.height) / 2, 0),
  );
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  double get _zoom => _view.value.getMaxScaleOnAxis().clamp(1, _mostZoom);

  /// Around the middle of the square, without leaving the photo.
  void _zoomTo(double zoom) {
    final middle = _view.toScene(const Offset(_side / 2, _side / 2));
    final seen = _side / zoom;
    double start(double middle, double length) =>
        (middle - seen / 2).clamp(0, max(0, length - seen));
    _view.value = Matrix4.diagonal3Values(zoom, zoom, 1)
      ..translateByDouble(
        -start(middle.dx, _shown.width),
        -start(middle.dy, _shown.height),
        0,
        1,
      );
  }

  Future<void> _keep() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final pixels = _shortest / _side;
      final corner = _view.toScene(Offset.zero) * pixels;
      final part = corner & Size.square(_side / _zoom * pixels);
      final kept = await croppedPhoto(widget.photo, part);
      if (mounted) Navigator.of(context).pop(kept);
    } catch (error) {
      debugPrint('Could not crop the photo: $error');
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Theme(
      // A photo is looked at on black, whatever the rest of the app is on.
      data: pawfolioDarkTheme,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: const Text('Recadrer la photo'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: Semantics(
                    label: 'La photo, à déplacer sous le cercle',
                    child: FittedBox(
                      child: SizedBox.square(
                        dimension: _side,
                        child: Stack(
                          children: [
                            InteractiveViewer(
                              transformationController: _view,
                              constrained: false,
                              maxScale: _mostZoom,
                              minScale: 1,
                              child: RawImage(
                                image: widget.photo,
                                width: _shown.width,
                                height: _shown.height,
                                fit: BoxFit.fill,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                            const Positioned.fill(
                              child: IgnorePointer(child: CustomPaint(painter: _CirclePainter())),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _failed
                          ? "La photo n'a pas pu être recadrée. Réessaie."
                          : 'Déplace la photo, et zoome avec deux doigts.',
                      textAlign: TextAlign.center,
                    ),
                    if (_mostZoom > 1)
                      Row(
                        children: [
                          const Icon(Icons.photo_outlined, size: 18),
                          Expanded(
                            child: ListenableBuilder(
                              listenable: _view,
                              builder: (context, _) => Slider(
                                value: _zoom,
                                min: 1,
                                max: _mostZoom,
                                onChanged: _busy ? null : _zoomTo,
                                semanticFormatterCallback: (zoom) =>
                                    'Zoom ${(zoom * 100).round()} %',
                              ),
                            ),
                          ),
                          const Icon(Icons.photo_outlined, size: 28),
                        ],
                      ),
                    const SizedBox(height: 12),
                    SubmitButton(label: 'Garder cette photo', busy: _busy, onPressed: _keep),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Dims what is around the circle: only the pet's own page shows the whole square.
class _CirclePainter extends CustomPainter {
  const _CirclePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final square = Offset.zero & size;
    final circle = square.deflate(1);
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(square)
          ..addOval(circle),
        Paint()..color = const Color(0x8C000000),
      )
      ..drawOval(
        circle,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white,
      );
  }

  @override
  bool shouldRepaint(_CirclePainter oldDelegate) => false;
}
