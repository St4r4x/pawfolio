import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../motion.dart';
import 'quick_action.dart';

/// How far to slide a line for its action to be done on release, as a share of its width.
const _far = 0.35;

/// A flick is enough from there on, at that speed.
const _flicked = 48.0;
const _fast = 800.0;

/// A line of a [TileCard] that can be slid sideways, onto the action behind it. The phone
/// vibrates once it is slid far enough: before that, letting go changes nothing.
class SwipeActions extends StatefulWidget {
  const SwipeActions({
    required this.child,
    this.toRight,
    this.toLeft,
    this.onSwiped,
    super.key,
  });

  /// Done by sliding to the right, or to the left. The line doesn't move that way without one.
  final QuickAction? toRight;
  final QuickAction? toLeft;

  /// Called when an action was done that way.
  final VoidCallback? onSwiped;
  final Widget child;

  @override
  State<SwipeActions> createState() => _SwipeActionsState();
}

class _SwipeActionsState extends State<SwipeActions> with SingleTickerProviderStateMixin {
  /// How far the line is from its place, to the right when positive.
  late final _offset = AnimationController.unbounded(value: 0, vsync: this);

  /// Whether letting go now does it.
  bool _armed = false;

  /// Whether the line is gone, or about to be back.
  bool _busy = false;

  /// Brings it back when it is still in its list long after it was cleared.
  Timer? _stillThere;

  @override
  void dispose() {
    _stillThere?.cancel();
    _offset.dispose();
    super.dispose();
  }

  QuickAction? get _revealed => switch (_offset.value) {
    > 0 => widget.toRight,
    < 0 => widget.toLeft,
    _ => null,
  };

  Future<void> _slideTo(double offset) => _offset.animateTo(
    offset,
    duration: AppMotion.durationOrInstant(context, AppMotion.microDuration),
    curve: AppMotion.microCurve,
  );

  void _follow(DragUpdateDetails details) {
    _offset.value += details.primaryDelta!;
    if (_revealed == null) _offset.value = 0;
    final armed = _offset.value.abs() > context.size!.width * _far;
    if (armed == _armed) return;
    HapticFeedback.selectionClick().ignore();
    setState(() => _armed = armed);
  }

  Future<void> _release(double velocity) async {
    final action = _revealed;
    final side = _offset.value.sign;
    final speed = velocity * side;
    final isDone = speed > -_fast && _armed || speed > _fast && _offset.value.abs() > _flicked;
    if (action == null || !isDone) return _putBack();
    widget.onSwiped?.call();
    if (action.clear case final clear?) {
      setState(() => _armed = _busy = true);
      final (cleared, _) = await (clear(), _slideTo(side * context.size!.width)).wait;
      if (!mounted) return;
      if (!cleared) return _putBack();
      _stillThere = Timer(const Duration(seconds: 5), _putBack);
    } else {
      _putBack().ignore();
      action.run();
    }
  }

  Future<void> _putBack() async {
    await _slideTo(0);
    if (mounted) setState(() => _armed = _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final actions = [?widget.toRight, ?widget.toLeft];
    return Semantics(
      customSemanticsActions: actions.isEmpty
          ? null
          : {for (final action in actions) CustomSemanticsAction(label: action.label): action.run},
      child: GestureDetector(
        // They would be read as a way to scroll.
        excludeFromSemantics: true,
        onHorizontalDragUpdate: _busy || actions.isEmpty ? null : _follow,
        onHorizontalDragEnd: _busy || actions.isEmpty
            ? null
            : (details) => _release(details.primaryVelocity ?? 0),
        onHorizontalDragCancel: _busy || actions.isEmpty ? null : _putBack,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _offset,
                builder: (_, _) => switch (_revealed) {
                  null => const SizedBox.shrink(),
                  final action => _Behind(
                    action,
                    armed: _armed,
                    side: _offset.value > 0 ? Alignment.centerLeft : Alignment.centerRight,
                  ),
                },
              ),
            ),
            AnimatedBuilder(
              animation: _offset,
              builder: (_, line) => Transform.translate(
                offset: Offset(_offset.value, 0),
                child: Material(
                  // In its place, the card behind it will do.
                  color: _offset.value == 0
                      ? Colors.transparent
                      : theme.cardTheme.color ?? theme.colorScheme.surfaceContainer,
                  child: line,
                ),
              ),
              child: widget.child,
            ),
          ],
        ),
      ),
    );
  }
}

/// What a line slides over: the action, brighter once letting go does it.
class _Behind extends StatelessWidget {
  const _Behind(this.action, {required this.armed, required this.side});

  final QuickAction action;
  final bool armed;
  final Alignment side;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final (background, foreground) = switch ((action.destructive, armed)) {
      (true, true) => (colorScheme.error, colorScheme.onError),
      (true, false) => (colorScheme.errorContainer, colorScheme.onErrorContainer),
      (false, true) => (colorScheme.primary, colorScheme.onPrimary),
      (false, false) => (colorScheme.primaryContainer, colorScheme.onPrimaryContainer),
    };
    final duration = AppMotion.durationOrInstant(context, AppMotion.microDuration);
    final icon = Icon(action.icon, size: 22, color: foreground);
    return ExcludeSemantics(
      child: AnimatedContainer(
        duration: duration,
        color: background,
        alignment: side,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: AnimatedScale(
          duration: duration,
          scale: armed ? 1.1 : 1,
          alignment: side,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              // It is what comes out first.
              if (side == Alignment.centerLeft) icon,
              Flexible(
                child: Text(
                  action.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall!.copyWith(color: foreground),
                ),
              ),
              if (side == Alignment.centerRight) icon,
            ],
          ),
        ),
      ),
    );
  }
}
