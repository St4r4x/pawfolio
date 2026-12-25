import 'package:flutter/material.dart';

import '../../../providers/problems_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/labeled_field.dart';

/// What the database accepts.
const _maxLength = 4000;

class ProblemForm extends StatefulWidget {
  const ProblemForm({super.key});

  @override
  State<ProblemForm> createState() => _ProblemFormState();
}

class _ProblemFormState extends State<ProblemForm> {
  final _message = TextEditingController();

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppFormSheet(
    title: 'Signaler un problème',
    action: 'Envoyer',
    validate: () => switch (_message.text.trim().length) {
      0 => "Raconte ce qui s'est passé.",
      > _maxLength => 'Ton message est trop long.',
      _ => null,
    },
    onSave: (container) => container.read(problemRecorderProvider).tell(_message.text.trim()),
    fields: [
      LabeledField(
        label: "Que s'est-il passé ?",
        child: TextField(
          controller: _message,
          minLines: 4,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Ce que tu voulais faire, et ce qui est arrivé à la place…',
          ),
        ),
      ),
      Text(
        "Partent avec ton message : la version de Pawfolio, le type de ton téléphone et les "
        "dernières erreurs de l'appli. Rien de ce que tu as noté sur tes animaux.",
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}
