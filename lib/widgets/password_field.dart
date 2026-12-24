import 'package:flutter/material.dart';

import 'labeled_field.dart';

/// A password, hidden until the user asks to see it.
class PasswordField extends StatefulWidget {
  const PasswordField({
    required this.controller,
    this.label = 'Mot de passe',
    this.isNew = false,
    this.focusNode,
    this.errorText,
    this.onSubmitted,
    super.key,
  });

  final TextEditingController controller;
  final String label;

  /// Being chosen rather than recalled: says how long it must be, and password
  /// managers offer one.
  final bool isNew;
  final FocusNode? focusNode;
  final String? errorText;

  /// Called from the keyboard. Null moves on to the next field instead.
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: widget.isNew ? '${widget.label} (6 caractères au moins)' : widget.label,
    child: TextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      obscureText: _hidden,
      autofillHints: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
      textInputAction: widget.onSubmitted == null ? TextInputAction.next : TextInputAction.done,
      onSubmitted: widget.onSubmitted == null ? null : (_) => widget.onSubmitted!(),
      decoration: InputDecoration(
        errorText: widget.errorText,
        suffixIcon: IconButton(
          icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
          tooltip: _hidden ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
          onPressed: () => setState(() => _hidden = !_hidden),
        ),
      ),
    ),
  );
}
