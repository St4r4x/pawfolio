import 'package:flutter/material.dart';

import '../motion.dart';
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

/// A card holding [tiles], with a thin line between them. A tile with a key opens when it
/// comes, and closes when it goes.
class TileCard extends StatefulWidget {
  const TileCard({required this.tiles, super.key});

  final List<Widget> tiles;

  @override
  State<TileCard> createState() => _TileCardState();
}

/// Beyond that many coming or going at once, it is another list: moving would only confuse.
const _few = 2;

typedef _Row = ({Widget tile, bool isNew, bool isGone});

class _TileCardState extends State<TileCard> {
  late List<_Row> _rows = [
    for (final tile in widget.tiles) (tile: tile, isNew: false, isGone: false),
  ];

  @override
  void didUpdateWidget(TileCard old) {
    super.didUpdateWidget(old);
    final before = {for (final tile in old.tiles) ?tile.key};
    final now = {for (final tile in widget.tiles) ?tile.key};
    final moves =
        !MediaQuery.disableAnimationsOf(context) &&
        before.difference(now).length <= _few &&
        now.difference(before).length <= _few;
    final rows = <_Row>[
      for (final tile in widget.tiles)
        (
          tile: tile,
          isNew: moves && tile.key != null && !before.contains(tile.key),
          isGone: false,
        ),
    ];
    if (moves) {
      for (final (index, (:tile, isNew: _, isGone: _)) in _rows.indexed) {
        if (tile.key == null || now.contains(tile.key)) continue;
        // Closes where it was: after the same one.
        final previous = index == 0 ? null : _rows[index - 1].tile.key;
        final at = index == 0 ? 0 : rows.indexWhere((row) => row.tile.key == previous) + 1;
        rows.insert(at, (tile: tile, isNew: false, isGone: true));
      }
    }
    _rows = rows;
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        for (final (index, (:tile, :isNew, :isGone)) in _rows.indexed)
          _TileRow(
            key: tile.key == null ? null : ValueKey(tile.key),
            opens: isNew,
            closes: isGone,
            onClosed: () => setState(
              () => _rows = [
                for (final row in _rows)
                  if (row.tile.key != tile.key) row,
              ],
            ),
            child: Column(
              children: [if (index > 0) const Divider(indent: 16, endIndent: 16), tile],
            ),
          ),
      ],
    ),
  );
}

/// A line of a [TileCard], that takes its place little by little, or leaves it.
class _TileRow extends StatefulWidget {
  const _TileRow({
    required this.opens,
    required this.closes,
    required this.onClosed,
    required this.child,
    super.key,
  });

  final bool opens;
  final bool closes;
  final VoidCallback onClosed;
  final Widget child;

  @override
  State<_TileRow> createState() => _TileRowState();
}

class _TileRowState extends State<_TileRow> with SingleTickerProviderStateMixin {
  late final _size = AnimationController(
    vsync: this,
    duration: AppMotion.transitionDuration,
    value: widget.opens ? 0 : 1,
  );
  late final _curved = CurvedAnimation(parent: _size, curve: AppMotion.microCurve);

  @override
  void initState() {
    super.initState();
    if (widget.opens) _size.forward();
    _size.addStatusListener((status) {
      if (status.isDismissed && widget.closes) widget.onClosed();
    });
  }

  @override
  void didUpdateWidget(_TileRow old) {
    super.didUpdateWidget(old);
    if (widget.closes == old.closes) return;
    widget.closes ? _size.reverse() : _size.forward();
  }

  @override
  void dispose() {
    _curved.dispose();
    _size.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizeTransition(
    sizeFactor: _curved,
    child: ExcludeSemantics(
      excluding: widget.closes,
      child: IgnorePointer(ignoring: widget.closes, child: widget.child),
    ),
  );
}
