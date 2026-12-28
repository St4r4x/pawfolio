import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../body_shape.dart';
import '../../models/pet.dart';
import '../../providers/clock_provider.dart';
import '../../providers/pets_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/deletion.dart';
import 'widgets/body_shape_picture.dart';

/// Which of three shapes a pet has, and what to do about it.
class BodyShapeForm extends ConsumerStatefulWidget {
  const BodyShapeForm({required this.pet, super.key});

  final Pet pet;

  @override
  ConsumerState<BodyShapeForm> createState() => _BodyShapeFormState();
}

class _BodyShapeFormState extends ConsumerState<BodyShapeForm> {
  late BodyShape? _shape = widget.pet.bodyCheck?.shape;

  @override
  Widget build(BuildContext context) {
    final pet = widget.pet;
    final existing = pet.bodyCheck;
    final shape = _shape;
    return AppFormSheet(
      title: 'Sa silhouette',
      petId: pet.id,
      validate: () => shape == null ? 'Choisis la silhouette qui lui ressemble.' : null,
      onSave: (container) async {
        await container.read(petsRepositoryProvider).setBodyCheck(
          pet.id,
          // Checked again today, even when nothing changed.
          (shape: shape!, on: DateUtils.dateOnly(container.read(clockProvider)())),
        );
        container.invalidate(petsProvider);
      },
      deletion: existing == null
          ? null
          : Deletion(
              label: 'Retirer la silhouette',
              done: 'Silhouette retirée',
              delete: (container) =>
                  container.read(petsRepositoryProvider).setBodyCheck(pet.id, null),
              restore: (container) =>
                  container.read(petsRepositoryProvider).setBodyCheck(pet.id, existing),
              refreshes: [petsProvider],
            ),
      fields: [
        Text(howToCheck(pet)),
        Column(
          spacing: 10,
          children: [
            for (final option in BodyShape.values)
              _Option(
                option,
                pet: pet,
                isChosen: option == shape,
                onTap: () => setState(() => _shape = option),
              ),
          ],
        ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option(this.shape, {required this.pet, required this.isChosen, required this.onTap});

  final BodyShape shape;
  final Pet pet;
  final bool isChosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData(colorScheme: colors, textTheme: text) = Theme.of(context);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: isChosen,
      child: Material(
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          // As wide either way, for nothing to move.
          side: BorderSide(
            color: isChosen ? colors.onSurface : colors.outlineVariant,
            width: 2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
            child: Row(
              spacing: 14,
              children: [
                BodyShapePicture(shape, species: pet.species),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(shape.label, style: text.titleMedium),
                      Text(signsOf(shape, pet.species), style: text.bodyMedium),
                      if (adviceFor(shape, pet) case final advice? when isChosen)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            advice,
                            style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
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
}
