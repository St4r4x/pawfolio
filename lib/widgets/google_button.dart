import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../auth_error_message.dart';
import '../providers/google_accounts_provider.dart';
import 'inline_error.dart';

/// Signs in or signs up with Google, above the form that does it with an email
/// address. Takes no room where that isn't possible.
class GoogleButton extends ConsumerStatefulWidget {
  const GoogleButton({super.key});

  @override
  ConsumerState<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends ConsumerState<GoogleButton> {
  bool _busy = false;
  String? _error;

  Future<void> _signIn(Future<void> Function() signIn) async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      // The router leaves this page by itself once signed in.
      await signIn();
    } catch (error) {
      if (mounted) setState(() => _error = authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(googleAccountsProvider);
    if (accounts == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    // The colors Google asks for:
    // https://developers.google.com/identity/branding-guidelines
    final (background, border, ink) = theme.brightness == Brightness.light
        ? (const Color(0xFFFFFFFF), const Color(0xFF747775), const Color(0xFF1F1F1F))
        : (const Color(0xFF131314), const Color(0xFF8E918F), const Color(0xFFE3E3E3));
    const label = 'Continuer avec Google';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: _busy ? null : () => _signIn(accounts.signIn),
          style: OutlinedButton.styleFrom(
            backgroundColor: background,
            disabledBackgroundColor: background,
            foregroundColor: ink,
            side: BorderSide(color: border),
            // The size and shape of the page's main button.
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: theme.textTheme.labelLarge,
          ),
          child: _busy
              ? SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: ink,
                    semanticsLabel: label,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset('assets/logos/google.svg', width: 20, height: 20),
                    const SizedBox(width: 12),
                    const Flexible(child: Text(label)),
                  ],
                ),
        ),
        if (_error != null) InlineError(_error!),
        const SizedBox(height: 20),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'ou avec ton email',
                // As bold as the labels of the form below.
                style: theme.textTheme.titleSmall!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}
