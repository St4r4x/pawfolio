import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/material.dart';

import '../insights.dart';
import '../motion.dart';
import 'quick_action.dart';

/// What holding something down shows: more about it, and what can be done with it.
class Peek {
  const Peek({required this.title, required this.actions, this.insights, this.picture});

  /// What it is about, for screen readers: on screen, it is what was held.
  final String title;

  /// Worth knowing, and not said on the line itself. Those that can't be loaded are left
  /// out.
  final Future<List<Insight>>? insights;
  final List<QuickAction> actions;

  /// Shown in place of what was held.
  final Widget? picture;
}

/// Something that can be held down for more: it lifts off the page, with a menu below.
class Peekable extends StatefulWidget {
  const Peekable({required this.peek, required this.child, this.options, super.key});

  /// Called once it is held.
  final Peek Function() peek;

  /// What a screen reader calls the menu, for something that it reads in several parts. A
  /// line that it reads at once can be held down as it is.
  final String? options;
  final Widget child;

  /// Does what holding down the closest one above [context] does. For a line where a tap has
  /// nothing better to do: not everyone finds out that it can be held.
  static void open(BuildContext context) =>
      context.findAncestorStateOfType<_PeekableState>()?._lift();

  @override
  State<Peekable> createState() => _PeekableState();
}

class _PeekableState extends State<Peekable> {
  /// Whether a finger is on it, and hasn't moved.
  bool _held = false;
  bool _lifted = false;

  Future<void> _lift() async {
    Feedback.forLongPress(context).ignore();
    final navigator = Navigator.of(context, rootNavigator: true);
    final box = context.findRenderObject()! as RenderBox;
    final place =
        box.localToGlobal(Offset.zero, ancestor: navigator.context.findRenderObject()) & box.size;
    final peek = widget.peek();
    setState(() {
      _held = false;
      _lifted = true;
    });
    final action = await showGeneralDialog<QuickAction>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fermer',
      barrierColor: Colors.black54,
      transitionDuration: AppMotion.durationOrInstant(context, AppMotion.transitionDuration),
      // Each part has its own, below.
      transitionBuilder: (_, _, _, page) => page,
      pageBuilder: (_, animation, _) =>
          _Lifted(peek, place: place, animation: animation, child: widget.child),
    );
    if (!mounted) return;
    setState(() => _lifted = false);
    action?.run();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: widget.options != null,
    label: widget.options,
    button: widget.options == null ? null : true,
    onTap: widget.options == null ? null : _lift,
    onLongPress: widget.options == null ? _lift : null,
    onLongPressHint: widget.options == null ? 'en savoir plus' : null,
    child: GestureDetector(
      excludeFromSemantics: true,
      onLongPressDown: (_) => setState(() => _held = true),
      onLongPressCancel: () => setState(() => _held = false),
      onLongPress: _lift,
      child: AnimatedScale(
        // It gives way under the finger, before it lifts.
        scale: _held && !MediaQuery.disableAnimationsOf(context) ? 0.97 : 1,
        duration: _held ? const Duration(milliseconds: 450) : AppMotion.microDuration,
        curve: Curves.easeIn,
        child: Opacity(opacity: _lifted ? 0 : 1, child: widget.child),
      ),
    ),
  );
}

enum _Part { lifted, menu }

class _Lifted extends StatelessWidget {
  const _Lifted(this.peek, {required this.place, required this.animation, required this.child});

  final Peek peek;

  /// Where what was held is on the page.
  final Rect place;
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final open = animation.drive(CurveTween(curve: AppMotion.entranceCurve));
    final colors = Theme.of(context).colorScheme;
    Widget panel(Widget child) => Material(
      color: colors.surfaceContainer,
      elevation: 8,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
    return Semantics(
      namesRoute: true,
      explicitChildNodes: true,
      label: peek.title,
      child: CustomMultiChildLayout(
        delegate: _Layout(
          place,
          margins: MediaQuery.viewPaddingOf(context) + const EdgeInsets.all(12),
          open: open,
        ),
        children: [
          LayoutId(
            id: _Part.lifted,
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: ScaleTransition(
                  scale: open.drive(Tween(begin: 1, end: 1.02)),
                  child: panel(
                    // Cut when there isn't enough room, rather than squeezed.
                    SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: peek.picture ?? SizedBox.fromSize(size: place.size, child: child),
                    ),
                  ),
                ),
              ),
            ),
          ),
          LayoutId(
            id: _Part.menu,
            child: FadeTransition(
              opacity: open,
              child: ScaleTransition(
                alignment: Alignment.topCenter,
                scale: open.drive(Tween(begin: 0.85, end: 1)),
                child: panel(_Menu(peek)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Leaves what was held where it is, with the menu right below, unless they have to go up
/// to fit in the screen.
class _Layout extends MultiChildLayoutDelegate {
  _Layout(this.place, {required this.margins, required this.open}) : super(relayout: open);

  final Rect place;
  final EdgeInsets margins;
  final Animation<double> open;

  static const _gap = 10.0;

  /// Less than that of it means nothing.
  static const _smallest = 56.0;

  @override
  void performLayout(Size size) {
    final room = margins.deflateRect(Offset.zero & size);
    final width = min(room.width, clampDouble(place.width, 280, 360));
    // The menu comes first: what was held is known already.
    final menu = layoutChild(
      _Part.menu,
      BoxConstraints(minWidth: width, maxWidth: width, maxHeight: room.height),
    );
    final left = room.height - menu.height - _gap;
    final lifted = layoutChild(
      _Part.lifted,
      BoxConstraints(maxWidth: room.width, maxHeight: left < _smallest ? 0 : left),
    );
    final below = lifted.height == 0 ? 0.0 : lifted.height + _gap;
    double leftOf(double width) =>
        clampDouble(place.left, room.left, max(room.left, room.right - width));
    final top = clampDouble(
      place.top,
      room.top,
      max(room.top, room.bottom - below - menu.height),
    );
    final at = Offset.lerp(place.topLeft, Offset(leftOf(lifted.width), top), open.value)!;
    positionChild(_Part.lifted, at);
    positionChild(_Part.menu, Offset(leftOf(width), at.dy + below));
  }

  @override
  bool shouldRelayout(_Layout old) => place != old.place || margins != old.margins;
}

class _Menu extends StatelessWidget {
  const _Menu(this.peek);

  final Peek peek;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (peek.insights case final insights?)
            AnimatedSize(
              duration: AppMotion.durationOrInstant(context, AppMotion.microDuration),
              alignment: Alignment.topCenter,
              child: FutureBuilder(
                future: insights,
                builder: (_, loaded) => switch (loaded.data) {
                  null || [] => const SizedBox(width: double.infinity),
                  final insights => _Insights(insights),
                },
              ),
            ),
          for (final action in peek.actions)
            ListTile(
              leading: Icon(action.icon, size: 22),
              title: Text(action.label),
              iconColor: action.destructive ? colors.error : colors.onSurface,
              textColor: action.destructive ? colors.error : null,
              onTap: () => Navigator.of(context).pop(action),
            ),
        ],
      ),
    );
  }
}

class _Insights extends StatelessWidget {
  const _Insights(this.insights);

  final List<Insight> insights;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final (:label, :value) in insights)
                MergeSemantics(
                  // On one line when both fit.
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    children: [
                      Text(label, style: text.bodySmall),
                      Text(value, style: text.titleSmall),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const Divider(),
      ],
    );
  }
}
