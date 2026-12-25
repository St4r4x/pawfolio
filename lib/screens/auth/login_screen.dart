import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../widgets/auth_page.dart';
import '../../widgets/credentials_form.dart';
import '../../widgets/google_button.dart';
import '../../widgets/home_screen_hint.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) => AuthPage(
    title: 'Pawfolio',
    message: 'Le carnet de santé de tes compagnons.',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // First: what is done in Safari is not found again from the icon.
        const HomeScreenHint(margin: EdgeInsets.only(bottom: 20)),
        const GoogleButton(),
        CredentialsForm(
          action: 'Se connecter',
          // The router leaves this page by itself once signed in.
          onSubmit: (email, password) => Supabase.instance.client.auth.signInWithPassword(
            email: email,
            password: password,
          ),
          belowPassword: Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => context.push('/forgot-password'),
              child: const Text('Mot de passe oublié ?'),
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => context.push('/signup'),
          child: const Text('Créer un compte'),
        ),
      ],
    ),
  );
}
