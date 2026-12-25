import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth_error_message.dart';
import '../../browser.dart';
import '../../email_validation.dart';
import '../../supabase_config.dart';
import '../../widgets/auth_page.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/submit_button.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController();
  String? _emailError;
  String? _error;
  bool _busy = false;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final valid = isValidEmail(_email.text);
    setState(() => _emailError = valid ? null : 'Entre une adresse email valide.');
    if (!valid || _busy) return;

    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        _email.text.trim(),
        redirectTo: kIsWeb
            ? '${Browser.current().address}'
            : SupabaseConfig.passwordResetRedirect,
      );
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      if (mounted) setState(() => _error = authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return AuthPage(
        title: 'Vérifie ta boîte mail',
        // Doesn't say whether there is an account: that is nobody else's
        // business.
        message:
            'Si un compte existe pour cet email, tu vas recevoir un lien de réinitialisation.',
        child: FilledButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Retour à la connexion'),
        ),
      );
    }
    return AuthPage(
      title: 'Mot de passe oublié',
      message: "Indique ton email, on t'envoie un lien pour réinitialiser ton mot de passe.",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LabeledField(
            label: 'Email',
            child: TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              decoration: InputDecoration(errorText: _emailError),
              onSubmitted: (_) => _submit(),
            ),
          ),
          if (_error != null) InlineError(_error!),
          const SizedBox(height: 24),
          SubmitButton(label: 'Envoyer le lien', busy: _busy, onPressed: _submit),
        ],
      ),
    );
  }
}
