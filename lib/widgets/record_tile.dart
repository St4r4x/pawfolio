import 'package:flutter/material.dart';

/// One line about a pet's health: a vaccination, a weight, a visit… The icon
/// tells them apart; colors are kept for statuses.
class RecordTile extends StatelessWidget {
  const RecordTile({
    required this.icon,
    required this.title,
    required this.details,
    this.onEdit,
    super.key,
  });

  final IconData icon;
  final String title;

  /// Shown on one line under the title, separated by dots.
  final List<String> details;

  /// Called when the line is tapped anywhere. Null makes it read-only.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: colors.surfaceContainerHighest,
        foregroundColor: colors.onSurface,
        child: Icon(icon, size: 20),
      ),
      title: Text(title),
      subtitle: Text(details.join(' · '), maxLines: 3, overflow: TextOverflow.ellipsis),
      trailing: onEdit == null
          ? null
          : Icon(
              Icons.edit_outlined,
              size: 20,
              color: colors.onSurfaceVariant,
              semanticLabel: 'Modifier',
            ),
      onTap: onEdit,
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
    // Room at the bottom for the last line to clear the + button.
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
    children: [
      ?header,
      TileCard(tiles: tiles),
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
