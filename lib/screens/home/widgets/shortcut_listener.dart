import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../models/pet.dart';
import '../../../providers/pets_provider.dart';
import '../../../shortcuts.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/pet_avatar.dart';
import '../../records/add_sheet.dart';
import '../../records/weight_form.dart';
import 'pet_form.dart';

/// Opens what was chosen by holding the app's icon down, above [child].
class ShortcutListener extends ConsumerStatefulWidget {
  const ShortcutListener({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<ShortcutListener> createState() => _ShortcutListenerState();
}

class _ShortcutListenerState extends ConsumerState<ShortcutListener> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(shortcutProvider, (_, shortcut) {
      // Once this page is built: it may only be opening.
      if (shortcut != null) scheduleMicrotask(() => _answer(shortcut));
    }, fireImmediately: true);
  }

  Future<void> _answer(Shortcut shortcut) async {
    if (!mounted) return;
    ref.read(shortcutProvider.notifier).set(null);
    if (shortcut == Shortcut.urgence) {
      unawaited(context.push('/urgence'));
      return;
    }
    final List<Pet> pets;
    try {
      pets = [
        for (final pet in await ref.read(petsProvider.future))
          if (!pet.isInMemory) pet,
      ];
    } catch (_) {
      return; // The home screen already says so.
    }
    if (!mounted) return;
    if (pets.isEmpty) {
      // It comes first.
      await showFormSheet(context, const PetForm());
    } else if (shortcut == Shortcut.ajouter) {
      await showAddSheet(context, pets);
    } else if (pets.length == 1 ? pets.single : await _choose(context, pets) case final pet?) {
      if (mounted) await showFormSheet(context, WeightForm(petId: pet.id));
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Asks which of [pets] is on the scales.
Future<Pet?> _choose(BuildContext context, List<Pet> pets) => showModalBottomSheet<Pet>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheetContext) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('Qui pèses-tu ?', style: Theme.of(context).textTheme.titleLarge),
          ),
          for (final pet in pets)
            ListTile(
              leading: PetAvatar(species: pet.species, radius: 20, photoUrl: pet.photoUrl),
              title: Text(pet.name),
              onTap: () => Navigator.of(sheetContext).pop(pet),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  ),
);
