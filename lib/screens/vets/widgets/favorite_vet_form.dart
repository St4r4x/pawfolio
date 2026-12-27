import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../models/favorite_vet.dart';
import '../../../providers/favorite_vets_provider.dart';
import '../../../vets/vet_clinic.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/labeled_field.dart';
import '../../../widgets/more_details.dart';

/// Corrects a favorite vet, since public sources often lack the phone number, or
/// adds one that they don't know at all.
class FavoriteVetForm extends StatefulWidget {
  const FavoriteVetForm({this.vet, super.key});

  /// The vet to change, or null for a new one.
  final FavoriteVet? vet;

  @override
  State<FavoriteVetForm> createState() => _FavoriteVetFormState();
}

class _FavoriteVetFormState extends State<FavoriteVetForm> {
  late final _name = TextEditingController(text: widget.vet?.clinic.name);
  late final _phone = TextEditingController(text: widget.vet?.clinic.phone);
  late final _onCallPhone = TextEditingController(text: widget.vet?.clinic.onCallPhone);
  late final _website = TextEditingController(text: widget.vet?.clinic.website);
  late final _address = TextEditingController(text: widget.vet?.clinic.address);
  late bool _isMain = widget.vet?.isMain ?? false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _onCallPhone.dispose();
    _website.dispose();
    _address.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_name.text.trim().isEmpty) return 'Indique le nom du vétérinaire.';
    for (final (controller, name) in [
      (_phone, 'de téléphone'),
      (_onCallPhone, 'de garde'),
    ]) {
      final phone = controller.text.trim();
      if (phone.isNotEmpty && !RegExp(r'^\+?[\d\s.()-]{3,}$').hasMatch(phone)) {
        return 'Vérifie le numéro $name.';
      }
    }
    if (_website.text.trim().isNotEmpty && websiteIn(_website.text) == null) {
      return "Vérifie l'adresse du site, par exemple clinique-du-parc.fr.";
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final vet = widget.vet;
    String? orNull(TextEditingController controller) {
      final text = controller.text.trim();
      return text.isEmpty ? null : text;
    }

    return AppFormSheet(
      title: vet == null ? 'Nouveau vétérinaire' : 'Modifier le vétérinaire',
      validate: _validate,
      onSave: (container) async {
        final repository = container.read(favoriteVetsRepositoryProvider);
        final clinic = VetClinic(
          id: vet?.clinic.id ?? 'manual/${const Uuid().v4()}',
          name: _name.text.trim(),
          latitude: vet?.clinic.latitude,
          longitude: vet?.clinic.longitude,
          address: orNull(_address),
          phone: orNull(_phone),
          onCallPhone: orNull(_onCallPhone),
          website: websiteIn(_website.text),
          hours: vet?.clinic.hours,
          takesEmergencies: vet?.clinic.takesEmergencies ?? false,
        );
        await (vet == null
            ? repository.add(clinic)
            : repository.update(
                FavoriteVet(id: vet.id, clinic: clinic, hoursSeenOn: vet.hoursSeenOn),
              ));
        if (_isMain != (vet?.isMain ?? false)) {
          await repository.setMain(_isMain ? clinic.id : null);
        }
        container.invalidate(favoriteVetsProvider);
      },
      fields: [
        LabeledField(
          label: 'Nom',
          child: TextField(controller: _name, textCapitalization: TextCapitalization.words),
        ),
        LabeledField(
          label: 'Téléphone',
          isOptional: true,
          child: TextField(controller: _phone, keyboardType: TextInputType.phone),
        ),
        LabeledField(
          label: 'Numéro de garde',
          isOptional: true,
          child: TextField(
            controller: _onCallPhone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              helperText: "Qui appeler quand c'est fermé : son répondeur le dit souvent. Tu le "
                  'retrouveras dans Urgence.',
              helperMaxLines: 3,
            ),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Vétérinaire principal'),
          subtitle: const Text("Proposé d'office pour un rendez-vous ou un vaccin."),
          value: _isMain,
          onChanged: (isMain) => setState(() => _isMain = isMain),
        ),
        MoreDetails(
          summary: 'site, adresse',
          isOpen: vet != null,
          children: [
            LabeledField(
              label: 'Site',
              isOptional: true,
              child: TextField(
                controller: _website,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  hintText: 'clinique-du-parc.fr',
                  helperText: 'Ou sa page pour prendre rendez-vous en ligne.',
                ),
              ),
            ),
            LabeledField(
              label: 'Adresse',
              isOptional: true,
              child: TextField(controller: _address, keyboardType: TextInputType.streetAddress),
            ),
          ],
        ),
      ],
    );
  }
}
