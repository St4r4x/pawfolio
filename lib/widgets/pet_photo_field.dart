import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../error_message.dart';
import '../providers/pet_photo_uploader_provider.dart';
import '../screens/photo_crop_screen.dart';
import 'inline_error.dart';
import 'pet_avatar.dart';

/// A pet's portrait, and the button that changes it.
class PetPhotoField extends ConsumerStatefulWidget {
  const PetPhotoField({
    required this.species,
    required this.photoUrl,
    required this.onChanged,
    this.ownerId,
    this.radius = 44,
    super.key,
  });

  final String species;
  final String? photoUrl;

  /// Whose pet it is, when it already exists.
  final String? ownerId;

  /// Called with null when going back to the drawing.
  final ValueChanged<String?> onChanged;
  final double radius;

  @override
  ConsumerState<PetPhotoField> createState() => _PetPhotoFieldState();
}

class _PetPhotoFieldState extends ConsumerState<PetPhotoField> {
  bool _uploading = false;
  String? _error;

  Future<void> _change() async {
    final choice = await _showSourceSheet(context, hasPhoto: widget.photoUrl != null);
    if (choice == null || !mounted) return;
    if (choice == _PhotoChoice.remove) {
      widget.onChanged(null);
      return;
    }
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final photo = await switch (choice) {
        _PhotoChoice.crop => ref.read(petPhotoLoaderProvider)(widget.photoUrl!),
        _PhotoChoice.camera => ref.read(petPhotoPickerProvider)(ImageSource.camera),
        _ => ref.read(petPhotoPickerProvider)(ImageSource.gallery),
      };
      if (photo == null || !mounted) return;
      final cropped = await ref.read(photoCropperProvider)(context, photo);
      if (cropped == null || !mounted) return;
      final url = await ref.read(petPhotoUploaderProvider)(cropped, ownerId: widget.ownerId);
      if (mounted) widget.onChanged(url);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      PetAvatar(species: widget.species, radius: widget.radius, photoUrl: widget.photoUrl),
      TextButton.icon(
        onPressed: _uploading ? null : _change,
        icon: _uploading
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.camera_alt_outlined, size: 18),
        label: Text(widget.photoUrl == null ? 'Ajouter une photo' : 'Changer la photo'),
      ),
      if (_error != null) InlineError(_error!),
    ],
  );
}

enum _PhotoChoice { crop, camera, gallery, remove }

Future<_PhotoChoice?> _showSourceSheet(BuildContext context, {required bool hasPhoto}) =>
    showModalBottomSheet<_PhotoChoice>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (choice, icon, label) in [
                if (hasPhoto) (_PhotoChoice.crop, Icons.crop, 'Recadrer la photo'),
                (_PhotoChoice.camera, Icons.camera_alt_outlined, 'Prendre une photo'),
                (_PhotoChoice.gallery, Icons.photo_library_outlined, 'Choisir dans la galerie'),
                if (hasPhoto) (_PhotoChoice.remove, Icons.pets, 'Revenir au dessin'),
              ])
                ListTile(
                  leading: Icon(icon),
                  title: Text(label),
                  onTap: () => Navigator.of(sheetContext).pop(choice),
                ),
            ],
          ),
        ),
      ),
    );
