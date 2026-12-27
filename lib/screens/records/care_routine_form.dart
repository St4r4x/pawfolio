import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../formatting.dart';
import '../../models/care_routine.dart';
import '../../providers/care_routines_provider.dart';
import '../../providers/clock_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/date_field.dart';
import '../../widgets/delete_record_button.dart';
import '../../widgets/labeled_field.dart';
import 'record_deletion.dart';

/// What to do again and again for a pet, and how often.
class CareRoutineForm extends ConsumerStatefulWidget {
  const CareRoutineForm({required this.petId, this.existing, super.key});

  final String petId;
  final CareRoutine? existing;

  @override
  ConsumerState<CareRoutineForm> createState() => _CareRoutineFormState();
}

class _CareRoutineFormState extends ConsumerState<CareRoutineForm> {
  late final _id = widget.existing?.id ?? const Uuid().v4();
  late final _name = TextEditingController(text: widget.existing?.name);
  late CareKind? _kind = widget.existing?.kind;
  late CareRhythm? _rhythm = widget.existing?.rhythm;

  /// Whether that is the user's choice, to keep whatever the care is.
  late bool _choseRhythm = widget.existing != null;
  late DateTime? _doneOn = widget.existing?.doneOn;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _choose(CareKind kind) => setState(() {
    if (!_choseRhythm) _rhythm = kind.usual;
    _kind = kind;
  });

  String? _problem() => switch (_kind) {
    null => 'Choisis un soin.',
    CareKind.other when _name.text.trim().isEmpty => 'Dis de quel soin il s\'agit.',
    _ => null,
  };

  /// As it will be saved. Null until it is known what it is.
  CareRoutine? get _routine {
    final existing = widget.existing;
    final (kind, rhythm) = (_kind, _rhythm);
    if (kind == null || rhythm == null) return null;
    return CareRoutine(
      id: _id,
      petId: widget.petId,
      kind: kind,
      name: kind == CareKind.other ? _name.text.trim() : null,
      rhythm: rhythm,
      // At the same rhythm, it keeps the day it may have been postponed to. Otherwise, it
      // starts today: a pet whose nails nobody cut for a year isn't eleven months late.
      dueFrom: existing != null && existing.rhythm == rhythm
          ? existing.dueFrom
          : DateUtils.dateOnly(ref.read(clockProvider)()),
      doneOn: _doneOn,
      doneBy: _doneOn != null && _doneOn == existing?.doneOn ? existing?.doneBy : null,
    );
  }

  Future<void> _save(ProviderContainer container) async {
    final repository = container.read(careRoutinesRepositoryProvider);
    await (widget.existing == null
        ? repository.create(_routine!)
        : repository.update(_routine!));
    container
      ..invalidate(allCareRoutinesProvider)
      ..invalidate(upcomingRemindersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final now = ref.watch(clockProvider)();
    final species = ref
        .watch(petsProvider)
        .value
        ?.where((pet) => pet.id == widget.petId)
        .firstOrNull
        ?.species;
    final rhythm = _rhythm;
    final last = _doneOn;
    return AppFormSheet(
      title: existing == null ? 'Nouveau soin courant' : 'Modifier le soin',
      petId: widget.petId,
      validate: _problem,
      onSave: _save,
      footer: existing == null ? null : DeleteRecordButton(recordDeletion(existing)),
      fields: [
        LabeledField(
          label: 'Quel soin',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChoiceChips<CareKind?>(
                options: {
                  for (final kind in {...CareKind.of(species ?? 'other'), ?existing?.kind})
                    kind: kind == CareKind.other ? 'Autre' : kind.label,
                },
                value: _kind,
                onChanged: (kind) => _choose(kind!),
              ),
              if (_kind?.advice case final advice?) NoticeLine(advice, icon: Icons.info_outline),
            ],
          ),
        ),
        if (_kind == CareKind.other)
          LabeledField(
            label: 'Son nom',
            child: TextField(
              controller: _name,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Nettoyer les gamelles, les yeux…',
                counterText: '',
              ),
            ),
          ),
        LabeledField(
          label: 'À faire',
          child: ChoiceChips<CareRhythm?>(
            options: {
              for (final rhythm in {...careRhythms, ?existing?.rhythm}) rhythm: rhythm.label,
            },
            value: rhythm,
            onChanged: (rhythm) => setState(() {
              _rhythm = rhythm;
              _choseRhythm = true;
            }),
          ),
        ),
        DateField(
          label: 'La dernière fois (facultatif)',
          date: last,
          // Someone of the household may already be a day further, on the other side of the world.
          lastDate: last != null && last.isAfter(now) ? last : now,
          onChanged: (date) => setState(() => _doneOn = date),
          onCleared: () => setState(() => _doneOn = null),
        ),
        if (_routine?.nextOn case final next?)
          NoticeLine(switch (daysUntil(next, now: now)) {
            <= 0 => "À faire dès aujourd'hui",
            _ => 'Prochain rappel le ${shortDate(next)}',
          }),
      ],
    );
  }
}
