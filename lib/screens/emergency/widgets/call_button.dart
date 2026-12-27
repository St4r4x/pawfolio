import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/link_opener_provider.dart';
import '../../../theme.dart';
import '../../../vets/vet_clinic.dart';
import '../../../widgets/inline_error.dart';

/// How much a [CallButton] stands out.
enum CallButtonStyle {
  /// The one to press, in red: there is never more than one on a page.
  first,

  /// As wide as its column.
  wide,

  /// At the end of a line that already shows the number.
  small,
}

/// Dials a number. It shows it too, to be typed on another phone.
class CallButton extends ConsumerWidget {
  const CallButton({
    required this.phone,
    required this.who,
    required this.style,
    required this.onFailure,
    super.key,
  });

  final String phone;

  /// Who answers, for screen readers.
  final String who;
  final CallButtonStyle style;

  /// Told what to do instead. Null once another try is made.
  final ValueChanged<String?> onFailure;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final number = phoneLabel(phone);
    void call() => openOrTell(
      ref,
      phoneLink(phone),
      onFailure,
      "Impossible d'ouvrir le téléphone. Compose le $number.",
    );
    final label = Text(
      style == CallButtonStyle.small ? 'Appeler' : number,
      semanticsLabel: 'Appeler $who, $number',
    );
    return switch (style) {
      CallButtonStyle.first => FilledButton.icon(
        onPressed: call,
        style: FilledButton.styleFrom(
          backgroundColor: emergencyRed,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(64),
          textStyle: theme.textTheme.titleLarge,
        ),
        icon: const Icon(Icons.call, size: 24),
        label: label,
      ),
      CallButtonStyle.wide => OutlinedButton.icon(
        onPressed: call,
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        icon: const Icon(Icons.call, size: 20),
        label: label,
      ),
      CallButtonStyle.small => OutlinedButton.icon(
        onPressed: call,
        style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
        icon: const Icon(Icons.call, size: 18),
        label: label,
      ),
    };
  }
}

/// Opens [link] in another app, or says [failure] through [onFailure].
Future<void> openOrTell(
  WidgetRef ref,
  Uri link,
  ValueChanged<String?> onFailure,
  String failure,
) async {
  onFailure(null);
  try {
    await ref.read(linkOpenerProvider)(link);
  } catch (error) {
    debugPrint('$error');
    onFailure(failure);
  }
}

/// Shows what [builder] makes, and below it what went wrong when a call can't be made.
class WithFailure extends StatefulWidget {
  const WithFailure({required this.builder, super.key});

  final Widget Function(BuildContext context, ValueChanged<String?> onFailure) builder;

  @override
  State<WithFailure> createState() => _WithFailureState();
}

class _WithFailureState extends State<WithFailure> {
  String? _failure;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      widget.builder(context, (failure) {
        if (mounted) setState(() => _failure = failure);
      }),
      if (_failure case final failure?) InlineError(failure),
    ],
  );
}
