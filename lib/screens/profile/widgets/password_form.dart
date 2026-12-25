import 'package:flutter/material.dart';

import '../../../password_validation.dart';
import '../../../providers/account_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/password_field.dart';

/// Another password, for someone already signed in. The current one isn't asked for:
/// whoever forgot it can still change it from here.
class PasswordForm extends StatefulWidget {
  const PasswordForm({super.key});

  @override
  State<PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends State<PasswordForm> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  String? _validate() {
    if (!isValidPassword(_password.text)) {
      return 'Le mot de passe doit contenir au moins 6 caractères.';
    }
    return _confirmation.text == _password.text ? null : 'Les mots de passe ne correspondent pas.';
  }

  @override
  Widget build(BuildContext context) => AppFormSheet(
    title: 'Changer de mot de passe',
    validate: _validate,
    onSave: (container) =>
        container.read(accountRepositoryProvider).setPassword(_password.text),
    fields: [
      PasswordField(label: 'Nouveau mot de passe', controller: _password, isNew: true),
      PasswordField(label: 'Confirmer le mot de passe', controller: _confirmation),
    ],
  );
}
