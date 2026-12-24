import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth_error_message.dart';
import '../email_validation.dart';
import '../password_validation.dart';
import 'inline_error.dart';
import 'labeled_field.dart';
import 'password_field.dart';
import 'submit_button.dart';

/// An address and a password, to sign in or to sign up.
class CredentialsForm extends StatefulWidget {
  const CredentialsForm({
    required this.action,
    required this.onSubmit,
    this.isNew = false,
    this.belowPassword,
    super.key,
  });

  /// The button's label.
  final String action;

  /// Called with a valid address and password. What it throws is shown under
  /// the fields.
  final Future<void> Function(String email, String password) onSubmit;

  /// For an account that is being created.
  final bool isNew;
  final Widget? belowPassword;

  @override
  State<CredentialsForm> createState() => _CredentialsFormState();
}

class _CredentialsFormState extends State<CredentialsForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  String? _emailError;
  String? _passwordError;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(() {
      if (!_emailFocus.hasFocus && _email.text.isNotEmpty) _validateEmail();
    });
    _passwordFocus.addListener(() {
      if (!_passwordFocus.hasFocus && _password.text.isNotEmpty) _validatePassword();
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  bool _validateEmail() {
    final valid = isValidEmail(_email.text);
    setState(() => _emailError = valid ? null : 'Entre une adresse email valide.');
    return valid;
  }

  bool _validatePassword() {
    final valid = isValidPassword(_password.text);
    setState(
      () => _passwordError = valid
          ? null
          : 'Le mot de passe doit contenir au moins 6 caractères.',
    );
    return valid;
  }

  Future<void> _submit() async {
    final emailValid = _validateEmail();
    final passwordValid = _validatePassword();
    if (!emailValid || !passwordValid || _busy) return;

    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await widget.onSubmit(_email.text.trim(), _password.text);
      // Lets the phone offer to remember them.
      TextInput.finishAutofillContext();
    } catch (error) {
      // authErrorMessage already handles the AuthRetryableFetchException before
      // AuthException ordering found on a real device: keep this one call.
      if (mounted) setState(() => _error = authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AutofillGroup(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledField(
          label: 'Email',
          child: TextField(
            controller: _email,
            focusNode: _emailFocus,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(errorText: _emailError),
          ),
        ),
        const SizedBox(height: 18),
        PasswordField(
          controller: _password,
          focusNode: _passwordFocus,
          isNew: widget.isNew,
          errorText: _passwordError,
          onSubmitted: _submit,
        ),
        widget.belowPassword ?? const SizedBox(height: 18),
        if (_error != null) InlineError(_error!),
        const SizedBox(height: 6),
        SubmitButton(label: widget.action, busy: _busy, onPressed: _submit),
      ],
    ),
  );
}
