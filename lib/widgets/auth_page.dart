import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'pet_avatar.dart';
import 'round_button.dart';

/// How far the page's rounded top rises over the picture, as on a pet's page.
const _overlap = 28.0;

/// The frame of every page seen before signing in: a dog and a cat, then a
/// title and a form on a rounded page that rises over them.
class AuthPage extends StatelessWidget {
  const AuthPage({
    required this.title,
    required this.child,
    this.message,
    this.compact = false,
    super.key,
  });

  final String title;
  final String? message;
  final Widget child;

  /// Leaves more room to the form.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    // Held sideways, a phone has little height to give to a picture.
    final screenHeight = MediaQuery.sizeOf(context).height;
    final height = (screenHeight * (compact ? 0.24 : 0.34)).clamp(140.0, 300.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The picture is light in dark mode too.
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        // The color of sheets, where every other form is: fields stand out on it.
        backgroundColor: theme.colorScheme.surfaceContainer,
        body: SingleChildScrollView(
          child: Stack(
            children: [
              SizedBox(height: height, child: const _Portraits()),
              Container(
                margin: EdgeInsets.only(top: height - _overlap),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainer,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(_overlap)),
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(title, style: theme.textTheme.headlineMedium),
                            ),
                            if (message != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                message!,
                                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                              ),
                            ],
                            const SizedBox(height: 24),
                            child,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (Navigator.canPop(context))
                Positioned(top: topInset + 6, left: 12, child: RoundButton.back(context)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The two halves of the app's icon, side by side.
class _Portraits extends StatelessWidget {
  const _Portraits();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final species in const ['dog', 'cat'])
          Expanded(
            child: ColoredBox(
              color: speciesBackdrop(species),
              child: Padding(
                // Some air above the ears, and nothing lost under the page.
                padding: EdgeInsets.only(
                  top: MediaQuery.paddingOf(context).top + 12,
                  bottom: _overlap - 10,
                ),
                child: SvgPicture.asset(
                  'assets/illustrations/pet_$species.svg',
                  alignment: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
