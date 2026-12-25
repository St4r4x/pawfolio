import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../formatting.dart';
import '../../../models/journal_entry.dart';
import '../../../providers/clock_provider.dart';
import '../../../widgets/record_tile.dart';

/// The way to a pet's journal, and the last thing written in it.
class JournalCard extends ConsumerWidget {
  const JournalCard({required this.petId, required this.last, super.key});

  final String petId;
  final JournalEntry? last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return TileCard(
      tiles: [
        ListTile(
          leading: CircleAvatar(
            backgroundColor: colors.surfaceContainerHighest,
            foregroundColor: colors.onSurface,
            child: const Icon(Icons.edit_note, size: 22),
          ),
          title: const Text('Journal'),
          subtitle: Text(switch (last) {
            JournalEntry(:final symptom, :final date) =>
              '${symptom.label}, ${pastDayLabel(date, now: ref.watch(clockProvider)())}',
            null => 'Symptômes et observations, pour ton véto',
          }),
          trailing: Icon(Icons.chevron_right, size: 20, color: colors.onSurfaceVariant),
          onTap: () => context.push('/pets/$petId/journal'),
        ),
      ],
    );
  }
}
