import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/whats_new_provider.dart';
import '../whats_new.dart';

/// Lists what [versions] brought. Without [action], there is only something to read; true
/// when it was tapped.
Future<bool> showWhatsNew(
  BuildContext context,
  List<VersionNews> versions, {
  String? action,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _WhatsNew(versions, action: action),
    ) ??
    false;

class _WhatsNew extends StatelessWidget {
  const _WhatsNew(this.versions, {this.action});

  final List<VersionNews> versions;
  final String? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Semantics(
              header: true,
              child: Text('Quoi de neuf ?', style: theme.textTheme.titleLarge),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (index, (:version, :news)) in versions.indexed) ...[
                    Padding(
                      padding: EdgeInsets.only(top: index == 0 ? 0 : 28),
                      child: Text('Version $version', style: muted),
                    ),
                    for (final (:title, :text) in news)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        // Read as a whole.
                        child: MergeSemantics(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 2,
                            children: [
                              Text(title, style: theme.textTheme.titleMedium),
                              Text(text, style: muted),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(action != null),
              child: Text(action ?? "C'est vu"),
            ),
          ),
        ],
      ),
    );
  }
}

/// Says what an update brought, once. Takes no room otherwise.
class WhatsNewCard extends ConsumerWidget {
  const WhatsNewCard({this.margin = EdgeInsets.zero, super.key});

  final EdgeInsets margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final versions = ref.watch(unreadNewsProvider).value ?? const [];
    if (versions.isEmpty) return const SizedBox.shrink();
    final news = ref.read(unreadNewsProvider.notifier);
    return Padding(
      padding: margin,
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
          leading: const Icon(Icons.auto_awesome_outlined),
          title: const Text('Pawfolio a été mis à jour'),
          subtitle: Text('${versions.first.news.first.title}, et d\'autres nouveautés.'),
          trailing: IconButton(
            icon: const Icon(Icons.close, size: 20),
            tooltip: 'Fermer',
            onPressed: news.markAsRead,
          ),
          onTap: () async {
            await showWhatsNew(context, versions);
            await news.markAsRead();
          },
        ),
      ),
    );
  }
}
