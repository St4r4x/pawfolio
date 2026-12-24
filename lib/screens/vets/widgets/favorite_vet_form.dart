import 'package:flutter/material.dart';

import '../../../models/favorite_vet.dart';
import '../../../providers/favorite_vets_provider.dart';
import '../../../vets/vet_clinic.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/labeled_field.dart';

/// Corrects a favorite vet. Public sources often lack the phone number.
class FavoriteVetForm extends StatefulWidget {
  const FavoriteVetForm({required this.vet, super.key});

  final FavoriteVet vet;

  @override
  State<FavoriteVetForm> createState() => _FavoriteVetFormState();
}

class _FavoriteVetFormState extends State<FavoriteVetForm> {
  late final _name = TextEditingController(text: widget.vet.clinic.name);
  late final _phone = TextEditingController(text: widget.vet.clinic.phone);
  late final _address = TextEditingController(text: widget.vet.clinic.address);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_name.text.trim().isEmpty) return 'Indique le nom du vétérinaire.';
    final phone = _phone.text.trim();
    if (phone.isNotEmpty && !RegExp(r'^\+?[\d\s.()-]{3,}$').hasMatch(phone)) {
      return 'Vérifie le numéro de téléphone.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final clinic = widget.vet.clinic;
    String? orNull(TextEditingController controller) {
      final text = controller.text.trim();
      return text.isEmpty ? null : text;
    }

    return AppFormSheet(
      title: 'Modifier le vétérinaire',
      validate: _validate,
      onSave: (container) async {
        await container.read(favoriteVetsRepositoryProvider).update(
          FavoriteVet(
            id: widget.vet.id,
            clinic: VetClinic(
              id: clinic.id,
              name: _name.text.trim(),
              latitude: clinic.latitude,
              longitude: clinic.longitude,
              address: orNull(_address),
              phone: orNull(_phone),
            ),
          ),
        );
        container.invalidate(favoriteVetsProvider);
      },
      fields: [
        LabeledField(
          label: 'Nom',
          child: TextField(controller: _name, textCapitalization: TextCapitalization.words),
        ),
        LabeledField(
          label: 'Téléphone (facultatif)',
          child: TextField(controller: _phone, keyboardType: TextInputType.phone),
        ),
        LabeledField(
          label: 'Adresse (facultatif)',
          child: TextField(controller: _address, keyboardType: TextInputType.streetAddress),
        ),
      ],
    );
  }
}
