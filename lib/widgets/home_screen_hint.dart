import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../browser.dart';

/// Tells how to get the app's icon on an iPhone, which never offers it by itself. Takes
/// no room anywhere else, nor once it is done.
class HomeScreenHint extends ConsumerWidget {
  const HomeScreenHint({this.margin = EdgeInsets.zero, super.key});

  final EdgeInsets margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final browser = ref.watch(browserProvider);
    if (browser == null || !browser.isApple || browser.isOnHomeScreen) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const ListTile(
          leading: Icon(Icons.ios_share),
          title: Text('Installe Pawfolio'),
          subtitle: Text(
            "Dans Safari, touche Partager, puis « Sur l'écran d'accueil ». Ouvre ensuite "
            'Pawfolio depuis son icône, pour recevoir ses rappels.',
          ),
        ),
      ),
    );
  }
}
