import 'package:flutter/material.dart';

/// The end of a form: what few people fill in, folded until it is asked for. Nothing there is
/// required, which is said once, at the top, rather than by each field.
///
/// Folded to add something, which is then done in a few taps. Open to change it: whatever is
/// known about it is in view, and what was missing is most often in there.
class MoreDetails extends StatefulWidget {
  const MoreDetails({
    required this.summary,
    required this.isOpen,
    required this.children,
    super.key,
  });

  /// What is in there, in a few words: nobody opens what they don't know about.
  final String summary;

  /// Whether to show it all from the start. It also opens by itself once this turns true, and
  /// never closes by itself.
  final bool isOpen;
  final List<Widget> children;

  /// Whether [context] is inside one, where a field has no need to say that it is optional.
  static bool holds(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_Inside>() != null;

  @override
  State<MoreDetails> createState() => _MoreDetailsState();
}

class _MoreDetailsState extends State<MoreDetails> {
  final _tile = ExpansibleController();

  @override
  void didUpdateWidget(MoreDetails old) {
    super.didUpdateWidget(old);
    if (!widget.isOpen || old.isOpen) return;
    // Not while the form is being laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tile.expand();
    });
  }

  @override
  void dispose() {
    _tile.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExpansionTile(
    controller: _tile,
    // Neutral, open or not: the main action is further down.
    iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
    textColor: Theme.of(context).colorScheme.onSurface,
    title: const Text('Plus de détails'),
    subtitle: Text(
      'Facultatif : ${widget.summary}',
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
    initiallyExpanded: widget.isOpen,
    // Typed text stays when it is folded again.
    maintainState: true,
    shape: const Border(),
    tilePadding: EdgeInsets.zero,
    childrenPadding: const EdgeInsets.only(top: 8),
    children: [
      _Inside(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 18,
          children: widget.children,
        ),
      ),
    ],
  );
}

class _Inside extends InheritedWidget {
  const _Inside({required super.child});

  @override
  bool updateShouldNotify(_Inside old) => false;
}
