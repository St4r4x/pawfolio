import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth_error_message.dart';
import '../../password_validation.dart';
import '../../providers/password_recovery_provider.dart';
import '../../widgets/auth_page.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/password_field.dart';
import '../../widgets/submit_button.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  String? _passwordError;
  String? _confirmationError;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  bool _validate() {
    final passwordValid = isValidPassword(_password.text);
    final confirmed = _confirmation.text == _password.text;
    setState(() {
      _passwordError = passwordValid
          ? null
          : 'Le mot de passe doit contenir au moins 6 caractères.';
      _confirmationError = confirmed ? null : 'Les mots de passe ne correspondent pas.';
    });
    return passwordValid && confirmed;
  }

  Future<void> _submit() async {
    if (!_validate() || _busy) return;

    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(password: _password.text));
      ref.read(isPasswordRecoveryProvider.notifier).clear();
      if (mounted) context.go('/');
    } catch (error) {
      if (mounted) setState(() => _error = authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthPage(
    title: 'Nouveau mot de passe',
    compact: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PasswordField(
          label: 'Nouveau mot de passe',
          controller: _password,
          isNew: true,
          errorText: _passwordError,
        ),
        const SizedBox(height: 18),
        PasswordField(
          label: 'Confirmer le mot de passe',
          controller: _confirmation,
          errorText: _confirmationError,
          onSubmitted: _submit,
        ),
        if (_error != null) InlineError(_error!),
        const SizedBox(height: 24),
        SubmitButton(label: 'Changer le mot de passe', busy: _busy, onPressed: _submit),
      ],
    ),
  );
}
