import 'package:flutter/material.dart';

import 'labeled_field.dart';

/// What the notes field holds, or null when it was left blank.
String? notesOrNull(TextEditingController controller) {
  final notes = controller.text.trim();
  return notes.isEmpty ? null : notes;
}

class NotesField extends StatelessWidget {
  const NotesField({
    required this.controller,
    required this.hint,
    this.label = 'Notes',
    this.isOptional = true,
    super.key,
  });

  final TextEditingController controller;
  final String hint;
  final String label;
  final bool isOptional;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: isOptional ? '$label (facultatif)' : label,
    child: TextField(
      controller: controller,
      minLines: 2,
      maxLines: 4,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(hintText: hint),
    ),
  );
}
