import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth_error_message.dart';
import '../../email_validation.dart';
import '../../password_validation.dart';
import '../../supabase_config.dart';
import '../../widgets/auth_brand_header.dart';
import '../../widgets/auth_card.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  String? _emailError;
  String? _passwordError;
  String? _error;
  bool _loading = false;
  bool _obscurePassword = true;

  /// The account exists, and waits for the link sent by email to be opened.
  bool _awaitingConfirmation = false;

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(() {
      if (!_emailFocus.hasFocus) _validateEmail();
    });
    _passwordFocus.addListener(() {
      if (!_passwordFocus.hasFocus) _validatePassword();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  bool _validateEmail() {
    final valid = isValidEmail(_emailController.text);
    setState(
      () => _emailError = valid ? null : 'Entre une adresse email valide.',
    );
    return valid;
  }

  bool _validatePassword() {
    final valid = isValidPassword(_passwordController.text);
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
    if (!emailValid || !passwordValid) return;

    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final response = await Supabase.instance.client.auth.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        // On the web, Supabase's configured site URL already is the app.
        emailRedirectTo: kIsWeb ? null : SupabaseConfig.emailConfirmationRedirect,
      );
      if (!mounted) return;
      // No session means the project asks for the address to be confirmed.
      if (response.session == null) {
        setState(() => _awaitingConfirmation = true);
      } else {
        context.go('/onboarding');
      }
    } catch (e) {
      // authErrorMessage (lib/auth_error_message.dart) already handles the
      // AuthRetryableFetchException-before-AuthException ordering fix from
      // live device testing (MVP final-review-fixes plan, commit d1e7306) —
      // don't reintroduce separate catch clauses here, keep this one call.
      setState(() => _error = authErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Créer un compte')),
      body: AuthCard(
        child: _awaitingConfirmation ? _buildConfirmation(context) : _buildForm(context),
      ),
    );
  }

  Widget _buildConfirmation(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.mark_email_unread_outlined,
          size: 48,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text('Vérifie ta boîte mail', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          'Ouvre le lien envoyé à ${_emailController.text.trim()} pour confirmer ton adresse, '
          'puis connecte-toi.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => context.go('/login'),
          child: const Text('Se connecter'),
        ),
      ],
    );
  }

  Widget _buildForm(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AuthBrandHeader(),
        const SizedBox(height: 32),
        TextField(
          controller: _emailController,
          focusNode: _emailFocus,
          decoration: InputDecoration(
            labelText: 'Email',
            errorText: _emailError,
          ),
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordController,
          focusNode: _passwordFocus,
          decoration: InputDecoration(
            labelText: 'Mot de passe',
            errorText: _passwordError,
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility : Icons.visibility_off,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          obscureText: _obscurePassword,
          autofillHints: const [AutofillHints.newPassword],
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text("S'inscrire"),
        ),
      ],
    );
  }
}
