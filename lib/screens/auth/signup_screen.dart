import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../browser.dart';
import '../../repositories/account_repository.dart';
import '../../supabase_config.dart';
import '../../widgets/auth_page.dart';
import '../../widgets/credentials_form.dart';
import '../../widgets/google_button.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  /// Set once the account exists, and waits for the link sent to this address
  /// to be opened.
  String? _awaitingConfirmation;

  Future<void> _signUp(String email, String password) async {
    final response = await Supabase.instance.client.auth.signUp(
      email: email,
      password: password,
      data: {onboardingKey: onboardingPending},
      emailRedirectTo: kIsWeb
          ? '${Browser.current().address}'
          : SupabaseConfig.emailConfirmationRedirect,
    );
    if (!mounted) return;
    // No session means the project asks for the address to be confirmed.
    if (response.session == null) {
      setState(() => _awaitingConfirmation = email);
    } else {
      context.go('/onboarding');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_awaitingConfirmation case final email?) {
      return AuthPage(
        title: 'Vérifie ta boîte mail',
        message: 'Ouvre le lien envoyé à $email pour confirmer ton adresse, puis connecte-toi. '
            'Rien reçu ? Tu as peut-être déjà un compte à cette adresse.',
        child: FilledButton(
          onPressed: () => context.go('/login'),
          child: const Text('Se connecter'),
        ),
      );
    }
    return AuthPage(
      title: 'Créer un compte',
      message: 'Pour retrouver le carnet de tes animaux sur tous tes appareils.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const GoogleButton(),
          CredentialsForm(action: "S'inscrire", isNew: true, onSubmit: _signUp),
        ],
      ),
    );
  }
}
