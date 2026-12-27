import 'package:flutter/material.dart';

/// What a line ends with when touching it leads to another page. Any other line that can be
/// touched ends with nothing: it opens a form or does something right away, which its words
/// say.
class LineEnd extends StatelessWidget {
  const LineEnd.page({super.key}) : _icon = Icons.chevron_right;

  /// For a page that isn't in the app: a site, or the phone's settings.
  const LineEnd.outside({super.key}) : _icon = Icons.open_in_new;

  final IconData _icon;

  @override
  Widget build(BuildContext context) =>
      Icon(_icon, size: 20, color: Theme.of(context).colorScheme.onSurfaceVariant);
}
