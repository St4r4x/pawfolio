import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../motion.dart';
import '../../../providers/gesture_hint_provider.dart';

/// Tells once what sliding and holding a reminder do. Takes no room afterwards.
class GestureHint extends ConsumerWidget {
  const GestureHint({this.margin = EdgeInsets.zero, super.key});

  final EdgeInsets margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AnimatedSize(
    // It closes while a reminder is still under the finger: the page can't jump.
    duration: AppMotion.durationOrInstant(context, AppMotion.transitionDuration),
    curve: AppMotion.microCurve,
    alignment: Alignment.topCenter,
    child: ref.watch(gestureHintProvider).value ?? false
        ? _build(context, ref)
        : const SizedBox(width: double.infinity),
  );

  Widget _build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const ListTile(
              leading: Icon(Icons.swipe_outlined),
              title: Text('Plus vite avec les doigts'),
              subtitle: Text(
                "Glisse un rappel vers la droite quand c'est fait, vers la gauche pour le reporter. "
                'Garde le doigt dessus pour en savoir plus.',
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: TextButton(
                onPressed: ref.read(gestureHintProvider.notifier).close,
                child: const Text('Compris'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
