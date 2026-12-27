import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/favorite_vet.dart';
import '../providers/favorite_vets_provider.dart';
import '../screens/vets/widgets/vet_actions.dart';
import 'choice_chips.dart';
import 'labeled_field.dart';

/// Which of the user's vets a record is with, while its form is open.
class VetChoice {
  /// For a record that exists already, with the vet it has.
  VetChoice.of(this._recorded) : _isNew = false;

  /// For a new one: the [likely] vet comes selected, or else the main one, or the only
  /// one there is.
  VetChoice.suggested({String? likely}) : _recorded = likely, _isNew = true;

  final String? _recorded;
  final bool _isNew;

  /// The one tapped, once one has been. Null inside means none of them.
  ({String? id})? _tapped;

  List<FavoriteVet> _clinics(List<FavoriteVet> vets) => onePerClinic(vets, keep: _recorded);

  FavoriteVet? _among(List<FavoriteVet> clinics) {
    FavoriteVet? find(String? id) => clinics.where((vet) => vet.id == id).firstOrNull;
    return switch (_tapped) {
      (:final id) => find(id),
      null when _isNew =>
        find(_recorded) ??
            clinics.where((vet) => vet.isMain).firstOrNull ??
            clinics.singleOrNull,
      null => find(_recorded),
    };
  }

  /// What to save. A record keeps its vet when the favorites couldn't be loaded.
  String? idAmong(List<FavoriteVet>? vets) =>
      vets == null ? (_isNew ? null : _recorded) : _among(_clinics(vets))?.id;
}

/// The user's vets, one tap away from each other. Shared by appointments and vaccines.
class VetField extends ConsumerStatefulWidget {
  const VetField(this.choice, {this.withActions = false, super.key});

  /// Kept by the form, which reads it to save.
  final VetChoice choice;

  /// Whether to offer to call the vet, and to go there.
  final bool withActions;

  @override
  ConsumerState<VetField> createState() => _VetFieldState();
}

class _VetFieldState extends ConsumerState<VetField> {
  @override
  Widget build(BuildContext context) {
    final choice = widget.choice;
    final vets = choice._clinics(ref.watch(favoriteVetsProvider).value ?? const []);
    final vet = choice._among(vets);
    return LabeledField(
      label: 'Vétérinaire',
      isOptional: true,
      child: vets.isEmpty
          ? Text(
              "Ajoute ton véto en favori dans l'onglet Vétos pour le retrouver ici.",
              style: Theme.of(context).textTheme.bodySmall,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ChoiceChips(
                  options: {for (final vet in vets) vet.id: vet.clinic.name},
                  value: vet?.id,
                  onChanged: (id) =>
                      setState(() => choice._tapped = (id: id == vet?.id ? null : id)),
                ),
                if (vet != null && widget.withActions) VetActions(vet.clinic),
              ],
            ),
    );
  }
}
