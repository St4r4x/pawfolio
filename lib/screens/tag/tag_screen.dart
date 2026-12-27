import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../error_message.dart';
import '../../export/tag_pdf.dart';
import '../../lost_pet.dart';
import '../../models/pet.dart';
import '../../pet_tag.dart';
import '../../providers/clock_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/tag_sharer_provider.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/labeled_field.dart';

/// A QR code to put on a pet's collar: whoever finds it scans it, and calls.
class TagScreen extends ConsumerWidget {
  const TagScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pets = ref.watch(petsProvider).value;
    final pet = pets?.where((pet) => pet.id == petId).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('QR code pour sa médaille')),
      body: pet == null
          ? Center(
              child: pets == null
                  ? const CircularProgressIndicator()
                  : const Text("Cet animal n'est plus là."),
            )
          : _Tag(pet: pet, pets: pets!),
    );
  }
}

class _Tag extends ConsumerStatefulWidget {
  const _Tag({required this.pet, required this.pets});

  final Pet pet;
  final List<Pet> pets;

  @override
  ConsumerState<_Tag> createState() => _TagState();
}

class _TagState extends ConsumerState<_Tag> {
  /// Whom the pet's sitter has to call: often the right person here too.
  late final _phone = TextEditingController(
    text: [
      widget.pet,
      ...widget.pets,
    ].map((pet) => phoneIn(pet.care.contact)).nonNulls.firstOrNull,
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _share(Future<void> Function(TagSharer share, String link) send) async {
    FocusScope.of(context).unfocus();
    final number = dialable(_phone.text);
    if (number == null) {
      setState(() => _error = 'Indique un numéro complet, par exemple 06 12 34 56 78.');
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await send(ref.read(tagSharerProvider), tagLink(number));
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final Pet(:name) = widget.pet;
    final number = dialable(_phone.text);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        Text(
          'Qui trouve $name scanne sa médaille avec son téléphone, et t\'appelle. Il ne faut ni '
          'Internet, ni Pawfolio.',
        ),
        const SizedBox(height: 18),
        LabeledField(
          label: 'Numéro à appeler',
          child: TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(hintText: '06 12 34 56 78'),
            onChanged: (_) => setState(() => _error = null),
          ),
        ),
        const SizedBox(height: 24),
        Semantics(
          label: number == null
              ? 'Aperçu de la médaille, sans numéro'
              : 'Aperçu de la médaille : $name et le ${spelled(_phone.text)} d\'un côté, le QR code '
                    'de l\'autre',
          image: true,
          excludeSemantics: true,
          child: Row(
            spacing: 16,
            children: [
              Expanded(
                child: _Disc(
                  child: FractionallySizedBox(
                    widthFactor: 0.78,
                    heightFactor: 0.46,
                    child: FittedBox(
                      child: Column(
                        children: [
                          Text(name, style: text.titleLarge?.copyWith(color: Colors.black)),
                          Text(
                            number == null ? '06 …' : spelled(_phone.text),
                            style: text.titleSmall?.copyWith(color: Colors.black),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _Disc(
                  child: number == null
                      ? const Icon(Icons.qr_code_2, size: 72, color: Colors.black26)
                      : FractionallySizedBox(
                          widthFactor: codeOnTag,
                          heightFactor: codeOnTag,
                          child: CustomPaint(painter: _CodePainter(TagCode(tagLink(number)))),
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        if (_error case final error?) InlineError(error),
        FilledButton.icon(
          onPressed: _busy
              ? null
              : () => _share((share, link) async {
                  final now = ref.read(clockProvider)();
                  final pdf = await buildTagPdf(
                    petName: name,
                    phone: spelled(_phone.text),
                    link: link,
                    now: now,
                  );
                  await share(pdf, 'application/pdf', 'Médaille de $name.pdf');
                }),
          icon: const Icon(Icons.print_outlined),
          label: Text(_busy ? 'Un instant…' : "L'imprimer à la bonne taille"),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () => _share((share, link) async {
                  await share(await tagPng(link), 'image/png', 'QR code de $name.png');
                }),
          icon: const Icon(Icons.ios_share),
          label: const Text("Partager l'image, pour la faire graver"),
        ),
        const SizedBox(height: 20),
        Text(
          "Le QR code ne contient que ce numéro. S'il change, refais la médaille.\n\n"
          "Scanne-la avec ton téléphone avant de l'accrocher. Elle ne remplace pas la puce : elle "
          'peut se perdre avec le collier.',
          style: text.bodySmall,
        ),
      ],
    );
  }
}

/// White in dark mode too: that is what gets printed, and what phones read best.
class _Disc extends StatelessWidget {
  const _Disc({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Center(child: child),
    ),
  );
}

void _paintCode(Canvas canvas, TagCode code, double square) {
  // Sharp edges: a blur between two squares is what makes a small code unreadable.
  final dark = Paint()
    ..color = Colors.black
    ..isAntiAlias = false;
  for (final (:row, :column, :length) in code.runs) {
    canvas.drawRect(
      Rect.fromLTWH(column * square, row * square, length * square, square),
      dark,
    );
  }
}

class _CodePainter extends CustomPainter {
  const _CodePainter(this.code);

  final TagCode code;

  @override
  void paint(Canvas canvas, Size size) => _paintCode(canvas, code, size.width / code.side);

  @override
  bool shouldRepaint(_CodePainter oldDelegate) => oldDelegate.code != code;
}

/// The code alone, with the white it needs around it, for a shop to engrave or to print.
Future<Uint8List> tagPng(String link) async {
  const square = 32.0;
  final code = TagCode(link);
  final side = (code.side + 2 * quietSquares) * square.toInt();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(Colors.white, BlendMode.src)
    ..translate(quietSquares * square, quietSquares * square);
  _paintCode(canvas, code, square);
  final picture = recorder.endRecording();
  final image = await picture.toImage(side, side);
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  } finally {
    picture.dispose();
    image.dispose();
  }
}
