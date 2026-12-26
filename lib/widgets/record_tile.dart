import 'package:flutter/material.dart';

import 'large_text.dart';

/// One line about a pet's health: a vaccination, a weight, a visit… The icon
/// tells them apart; colors are kept for statuses.
class RecordTile extends StatelessWidget {
  const RecordTile({
    required this.icon,
    required this.title,
    required this.details,
    this.date,
    this.onEdit,
    this.maxLines = 3,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;

  /// Shown on one line under the title, separated by dots.
  final List<String> details;

  /// Shown at the end of the line, in place of the pencil, or with the details
  /// when text is enlarged.
  final String? date;

  /// Called when the line is tapped anywhere. Null makes it read-only.
  final VoidCallback? onEdit;

  /// How much of the details to show. Null for all of them.
  final int? maxLines;

  /// A button below the text.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dateBelow = date != null && usesLargeText(context);
    final tile = ListTile(
      leading: CircleAvatar(
        backgroundColor: colors.surfaceContainerHighest,
        foregroundColor: colors.onSurface,
        child: Icon(icon, size: 20),
      ),
      title: Text(title),
      subtitle: Text(
        [if (dateBelow) date!, ...details].join(' · '),
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      ),
      trailing: switch (date) {
        _ when dateBelow => null,
        final date? => Text(date, style: Theme.of(context).textTheme.bodySmall),
        null when onEdit != null => Icon(
          Icons.edit_outlined,
          size: 20,
          color: colors.onSurfaceVariant,
          semanticLabel: 'Modifier',
        ),
        null => null,
      },
      onTap: onEdit,
    );
    if (action == null) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tile,
        // Lined up with the text above.
        Padding(padding: const EdgeInsets.fromLTRB(60, 0, 16, 4), child: action),
      ],
    );
  }
}

/// A scrolling page of [tiles], grouped in one card.
class RecordList extends StatelessWidget {
  const RecordList({required this.tiles, this.header, super.key});

  final Widget? header;
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      ?header,
      if (tiles.isNotEmpty) TileCard(tiles: tiles),
    ],
  );
}

/// A card holding [tiles], with a thin line between them.
class TileCard extends StatelessWidget {
  const TileCard({required this.tiles, super.key});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        for (final (index, tile) in tiles.indexed) ...[
          if (index > 0) const Divider(indent: 16, endIndent: 16),
          tile,
        ],
      ],
    ),
  );
}
